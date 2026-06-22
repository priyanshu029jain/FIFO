//write back buffer from L3 to RAM
//store both addr and data when the dirty word is avict from L3 cache

module victim_Async_FIFO (
    //write signal
    input wire clk_wr,
    input wire rst_wr,
    input wire en_wr,
    input wire [7:0] data_in,
    input wire [3:0] addr_in,
    output reg full,

    //read signal
    input wire clk_rd,
    input wire rst_rd,
    input wire en_rd,
    output wire [7:0] data_out,
    output wire [3:0] addr_out,
    output reg empty,

    //snooping
    input wire snoop_en,
    input wire [3:0] snoop_addr,
    output wire [7:0] snoop_data,
    output reg snoop_hit
  );

  // =========================================================================
  // Declaration of memory, address and vaild array
  // =========================================================================
  reg [7:0] mem_array [0:15]; //store the data
  reg [3:0] addr_array [0:15]; // store the address

  // =========================================================================
  // STABLE BACK-DECODING OF SYNCHRONIZED POINTERS (clk_wr Domain)
  // =========================================================================
  reg [4:0] rd_bin_sync;
  integer j;
  
  always @(*) begin : gray_to_bin
    rd_bin_sync[4] = rd_gray_sync2[4];
    for (j = 3; j >= 0; j = j - 1) begin
      rd_bin_sync[j] = rd_bin_sync[j+1] ^ rd_gray_sync2[j];
    end
  end

  // =========================================================================
  // Write mergeing / collapsing
  // =========================================================================
  reg rewrite_hit; // high when collap slot hit
  reg [3:0] rewrite_ptr; //points to that hit slot

  task automatic double_write;
    input [3:0] addr;
    output found_hit;
    output [3:0] found_ptr;
    reg [4:0] current_ptr;

    begin
      found_hit = 1'b0;
      found_ptr = 4'h0;
      current_ptr = rd_bin_sync;

      while(current_ptr != wr_bin)
      begin
        if(addr_array[current_ptr[3:0]] == addr)
        begin
          found_hit = 1'b1;
          found_ptr = current_ptr[3:0];
        end
        
          current_ptr = current_ptr + 1;
    end
  end
  endtask

  // =========================================================================
  // READ and WRITE opration on FIFO
  // =========================================================================
  //pointers which represent address of read and write
  reg [4:0] rd_ptr, wr_ptr;

  // write/enqueue opration to FIFO
  always @(posedge clk_wr)
  begin : Enqueue
    if(en_wr && !full)
    begin
      //checking for already enqueued word
      double_write(addr_in, rewrite_hit, rewrite_ptr);

      if(rewrite_hit)
        mem_array[rewrite_ptr] <= data_in;
      else
      begin
        mem_array[wr_ptr[3:0]] <= data_in;
        addr_array[wr_ptr[3:0]] <= addr_in;
      end
    end
  end

  // read/dequeue opration from FIFO
  assign  data_out = mem_array[rd_ptr[3:0]];
  assign addr_out = addr_array[rd_ptr[3:0]];


  // =========================================================================
  // snooping / forwarding of hit data
  // =========================================================================
  reg [3:0] hit_addr;

  always @(*)
  begin :snooping
    if(!empty && snoop_en)
    begin
      double_write (snoop_addr, snoop_hit, hit_addr);
    end
  end

  assign snoop_data = (snoop_hit && snoop_en) ? mem_array[hit_addr] :8'h00;

  // =========================================================================
  // pointer in gray and binary
  // =========================================================================
  reg [4:0] rd_bin, wr_bin; // binary representation of gray pointer
  reg [4:0] rd_gray, wr_gray; // pointers holds gray code of current address

  // assign the binary convert address to read and write pointers
  always @( *)
  begin : pointer_transfer
    rd_ptr = rd_bin[3:0];
    wr_ptr = wr_bin[3:0];
  end

  // =========================================================================
  // 2-stage of synchronization pipeline
  // =========================================================================
  reg [4:0] rd_gray_sync1, wr_gray_sync1;
  reg [4:0] rd_gray_sync2, wr_gray_sync2;

  //synchronizing the read gray pointer
  //sampled by write clock
  always @(posedge clk_wr or posedge rst_wr)
  begin :synchroniz_rd_ptr
    if(rst_wr)
    begin
      rd_gray_sync1 <= 5'b0;
      rd_gray_sync2 <= 5'b0;
    end
    else
    begin
      rd_gray_sync1 <= rd_gray;
      rd_gray_sync2 <= rd_gray_sync1;
    end
  end

  //synchronizing the write gray pointer
  //sampled bu read clcok
  always @(posedge clk_rd or posedge rst_rd)
  begin :synchroniz_wr_ptr
    if(rst_rd)
    begin
      wr_gray_sync1 <= 5'b0;
      wr_gray_sync2 <= 5'b0;
    end
    else
    begin
      wr_gray_sync1 <= wr_gray;
      wr_gray_sync2 <= wr_gray_sync1;
    end
  end

  // =========================================================================
  // pointer advancement and binary to gray
  // =========================================================================
  wire [4:0] rd_bin_next, wr_bin_next; // holds binary code of next address
  wire [4:0] rd_gray_next , wr_gray_next ;// pointers holds gray code of next address

  // calculating the next read address
  assign rd_bin_next = rd_bin + (en_rd && !empty);
  assign rd_gray_next = rd_bin_next ^ (rd_bin_next >> 1);

  //assign the next to current address holder
  always @(posedge clk_rd or posedge rst_rd)
  begin: advancement_rd_ptr
    if(rst_rd)
    begin
      rd_bin <= 5'b0;
      rd_gray <= 5'b0;
    end
    else
    begin
      rd_bin <= rd_bin_next;
      rd_gray <= rd_gray_next;
    end
  end

  // calculating the next write address
  assign wr_bin_next = wr_bin + (en_wr && !full);
  assign wr_gray_next = wr_bin_next ^ (wr_bin_next >> 1);

  //assigning the next to current address holder
  always @(posedge clk_wr or posedge rst_wr)
  begin: advancement_wr_ptr
    if(rst_wr)
    begin
      wr_bin <= 5'b0;
      wr_gray <= 5'b0;
    end
    else
    begin
      wr_bin <= wr_bin_next;
      wr_gray <= wr_gray_next;
    end
  end

  // =========================================================================
  // full and empty flag logic
  // =========================================================================

  //checking the read gray with sync write to avoid jitter from high speed
  always @(posedge clk_rd or posedge rst_rd)
  begin: empty_flag
    if(rst_rd)
      empty <= 1'b1;
    else
      empty <= (rd_gray_next == wr_gray_sync2);
  end

  //checking the write gray with sync read to avoid jitter from high speed
  always @(posedge clk_wr or posedge rst_wr)
  begin: full_flag
    if(rst_wr)
      full <= 1'b0;
    else
      full <= ((wr_gray_next ^ rd_gray_sync2) == 5'b11000);
  end

endmodule
