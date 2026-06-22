module Async_FIFO (
    input wire clk_wr,
    input wire rst_wr,
    input wire en_wr,
    input wire [7:0] data_in,
    output reg full,

    input wire clk_rd,
    input wire rst_rd,
    input wire en_rd,
    output wire [7:0] data_out,
    output reg empty
  );

  // =========================================================================
  // READ and WRITE opration on FIFO
  // =========================================================================

  // decalartion of memory and pointers which represent address of read and write
  reg [7:0] mem_array [0:15];
  reg [4:0] rd_ptr, wr_ptr;

  // write/enqueue opration to FIFO
  always @(posedge clk_wr)
  begin : write_opration
    if(en_wr && !full)
      mem_array[wr_ptr[3:0]] <= data_in;
  end

  // read/dequeue opration from FIFO
  assign data_out = mem_array[rd_ptr[3:0]];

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
  always @(posedge clk_rd or posedge rst_rd) begin: empty_flag
    if(rst_rd) empty <= 1'b1;
    else empty <= (rd_gray_next == wr_gray_sync2);
  end

  //checking the write gray with sync read to avoid jitter from high speed
  always @(posedge clk_wr or posedge rst_wr) begin: full_flag
    if(rst_wr) full <= 1'b1;
    else full <= ((wr_gray_next ^ rd_gray_sync2) == 5'b11000);
  end

endmodule
