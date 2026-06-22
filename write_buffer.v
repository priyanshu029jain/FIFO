

module write_buffer (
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
    output wire empty
  );

  //declaration of memory array and pointers
  reg [7:0] data_array [0:15];
  reg [3:0] addr_array [0:15];
  reg [4:0] rd_ptr, wr_ptr;

  //full and empty flags condition
  assign full = ((rd_ptr ^ wr_ptr) == 5'b1_0000 ); // same but msb are different
  assign empty = (rd_ptr == wr_ptr); // exact same

  // reading drom FIFO as read is combinational
  assign data_out = data_array[rd_ptr[3:0]];
  assign addr_out = addr_array[rd_ptr[3:0]];

  //FIFO and pointer updatetion logic
  always @(posedge clk)
  begin

    //reset the pointers
    if(!rst_n)
    begin : reset
      rd_ptr <= 5'b00000;
      wr_ptr <= 5'b00000;
    end

    else
    begin
      // Enqueue execution check
      if(wr && !full)
      begin : enqueue
        data_array[wr_ptr[3:0]] <= data_in;
        addr_array[wr_ptr[3:0]] <= data_in;
        wr_ptr <= wr_ptr + 1'b1;
      end

      // Dequeue execution check
      if(rd && !empty)
      begin : dequeue
        rd_ptr <= rd_ptr + 1'b1;
      end

    end
  end
endmodule
