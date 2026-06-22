// write back buffer from L2 cache to l3
// store bath addr and data when the dirty word is avict from L2 cache
module victim_FIFO (
    input wire clk,
    input wire rst_n,

    //write signals
    input wire wr,
    input wire [7:0] data_in,
    input wire [3:0] addr_in,
    output wire full,

    //read signals
    input wire rd,
    output wire [7:0] data_out,
    output wire [3:0] addr_out,
    output wire empty,

    //snooping
    input wire snoop_en,
    input wire [3:0] snoop_addr,
    output wire [7:0] snoop_data,
    output reg snoop_hit
  );

  //declaration of memory array and pointers
  reg [7:0] data_array [0:15];
  reg [3:0] addr_array [0:15];
  reg valid_array [0:15];
  reg [4:0] rd_ptr, wr_ptr;

  // Local helper registers for sequential execution evaluation
  reg rewrite_hit;
  reg [3:0] rewrite_ptr;
  reg [3:0] hit_addr;

  //full and empty flags condition
  assign full = ((rd_ptr ^ wr_ptr) == 5'b1_0000 ); // same vector but msb are different
  assign empty = (rd_ptr == wr_ptr); // exact same

  // reading drom FIFO as read is combinational
  assign data_out = data_array[rd_ptr[3:0]];
  assign addr_out = addr_array[rd_ptr[3:0]];


  task double_write;
    input [3:0] addr;
    output found_hit;
    output [3:0] found_ptr;
    integer j;
    begin
      found_hit = 1'b0;
      found_ptr = 4'h0;

      for(j =0; j< 16; j= j+1)
      begin 
        if(addr == addr_array[j] && valid_array[j])
        begin
          found_hit = 1'b1;
          found_ptr = j[3:0];
        end
      end

    end
  endtask

  //FIFO and pointer updatetion logic
  integer k;
  always @(posedge clk)
  begin

    //reset the pointers
    if(!rst_n)
    begin : reset
      rd_ptr <= 5'b00000;
      wr_ptr <= 5'b00000;

      for(k =0; k <16; k= k+1)
        valid_array[k] <= 1'b0;

    end

    else
    begin
      // Enqueue execution check
      if(wr && !full)
      begin : enqueue
        //checking for already enqueyed word
        double_write(addr_in, rewrite_hit, rewrite_ptr);

        if(rewrite_hit)
        begin: rewrite_word_data
          data_array[rewrite_ptr] <= data_in;
        end

        else
        begin: adding_new_word
          data_array[wr_ptr[3:0]] <= data_in;
          addr_array[wr_ptr[3:0]] <= addr_in;
          valid_array[wr_ptr[3:0]] <= 1'b1;
          wr_ptr <= wr_ptr + 1'b1;
        end

      end

      // Dequeue execution check
      if(rd && !empty)
      begin : dequeue
        valid_array[rd_ptr[3:0]] <= 1'b0;
        rd_ptr <= rd_ptr + 1'b1;
      end

    end
  end

  

  assign snoop_data = (snoop_hit && snoop_en) ? data_array[hit_addr] : 8'h00;
  //snoop out the data that is avicted and not updated the destination
  //and already called backed by source
  always @(*)
  begin :snooping
    integer i;
    snoop_hit = 1'b0;
    hit_addr = 4'h0;

    if(!empty && snoop_en)
      for(i=0; i<16; i = i+1)
      begin 
        if(snoop_addr == addr_array[i] && valid_array[i])
        begin
          snoop_hit = 1'b1;
          hit_addr = i[3:0];
        end
      end
  end
endmodule
