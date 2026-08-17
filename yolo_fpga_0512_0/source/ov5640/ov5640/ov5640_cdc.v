//øÁ ±÷””Ú
module ov5640_cdc #(
    parameter DATA_WIDTH = 24,
    parameter DEVICE = "PG"
)
(
    input         cam_clk    ,
    input         cam_rst    ,

    input [DATA_WIDTH-1 : 0]   s_data     ,
    input                      s_valid    ,
    input                      s_hsync    ,
    input                      s_vsync    ,

    input                      video_clk  ,
    input                      video_rst  ,
    output [DATA_WIDTH-1 : 0]  video_data ,
    output                     video_valid,
    output                     video_hsync,
    output                     video_vsync
);


    wire empty;
    wire full ;
    wire rd_rst_busy;
    wire wr_rst_busy;
    wire data_valid ;
    wire wr_en;
    wire rd_en;

    wire [DATA_WIDTH : 0] din;
    wire [DATA_WIDTH : 0] dout;

    assign din = {s_hsync, s_data};

    assign rd_en       = !empty;
    assign video_data  = dout[DATA_WIDTH-1 : 0] ;
    assign video_hsync = dout[DATA_WIDTH]   ;
    



    reg s_vsync_reg;
    always @(posedge cam_clk) begin
        if (cam_rst) begin
            s_vsync_reg <= 1'b0;
        end else begin
            s_vsync_reg <= s_vsync;
        end
    end

    (* PAP_MARK_ASYNC = "TRUE" *)reg [3:0] sync_shift_reg;
    always @(posedge video_clk) begin
        if (video_rst) begin
            sync_shift_reg <= 4'b0000;
        end else begin
            sync_shift_reg <= {sync_shift_reg[2:0], s_vsync_reg};
        end
    end
    assign video_vsync = sync_shift_reg[3];



    assign wr_en = !full & s_valid;

    // reg video_valid_r;
    // always @(posedge video_clk) begin
    //     video_valid_r <= rd_en;
    // end
    // assign video_valid = video_valid_r;
    // ov5640_cdc_fifo ov5640_cdc_fifo (
    //   .wr_clk(cam_clk),                // input
    //   .wr_rst(cam_rst),                // input
    //   .wr_en(wr_en),                  // input
    //   .wr_data(din),              // input [24:0]
    //   .wr_full(full),              // output
    
    //   .rd_clk(video_clk),                // input
    //   .rd_en(rd_en),                  // input
    //   .rd_data(dout),              // output [24:0]
    //   .rd_empty(empty),            // output
    //   .rd_rst(video_rst),                // input
    //   .almost_full(),      // output
    //   .almost_empty()     // output
    // );



    // reg video_valid_r;
    // always @(posedge video_clk) begin
    //     video_valid_r <= rd_en;
    // end
    assign video_valid = rd_en;
    ov5640_cdc_fifo_D ov5640_cdc_fifo (
      .wr_clk(cam_clk),                // input
      .wr_rst(cam_rst),                // input
      .wr_en(wr_en),                  // input
      .wr_data(din),              // input [24:0]
      .full(full),              // output
    
      .rd_clk(video_clk),                // input
      .rd_en(rd_en),                  // input
      .rd_data(dout),              // output [24:0]
      .empty(empty),            // output
      .rd_rst(video_rst),                // input
      .almost_full(),      // output
      .almost_empty()     // output
    );



endmodule