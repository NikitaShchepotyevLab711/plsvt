module soc_top #(
    parameter integer CLK_FREQ_HZ  = 4_000_000,
    parameter integer SYNC_FREQ_HZ = 32
) (
    input  wire bb_clk_in,
    output wire bb_clk_out,
    output wire bb_apb_sync_clk,
    output wire clk_to_mezokia,
    input  wire reset_n_from_mezokia,
    input  wire cfg_data,
    input  wire cfg_frame,
    input  wire SDO,
    output wire SDI,
    output wire SCK,
    output wire CLRn,
    output wire LDAc,
    output wire CSn,
    input  wire ADC_SCLK,
    input  wire ADC_SDOFS,
    input  wire ADC_SDO,
    output wire ADC_SDIFS,
    output wire ADC_SDI,
    output wire ADC_SE,
    output wire ADC_MCLK,
    output wire ADC_RESETn,
    output wire adc_serial_data,
    output wire adc_serial_frame
);

wire sync_pulse;
wire rst_l_internal;
wire adc_capture_request;
wire adc_sync = adc_capture_request;
// 32 ADC samples/s alternative: replace the line above with
// wire adc_sync = sync_pulse;
// The 0x20 USB reporting rate is independent and remains 3200 packets/s.
wire [15:0] adc_sample;
wire [2:0] adc_channel;
wire adc_rd_en;

wire adc_serial_data_prebuf;
wire adc_serial_frame_prebuf;

assign bb_clk_out = bb_clk_in;
assign bb_apb_sync_clk = bb_clk_in;
// Keep off-chip reset outputs on the short, unbuffered input path.
assign CLRn = reset_n_from_mezokia;

// Distribute the external reset through one placed logic buffer internally.
xci2_buf reset_distribution_buf (
    .a(reset_n_from_mezokia), .y(rst_l_internal)
);

xci2_buf adc_reset_output_buf (
    .a(reset_n_from_mezokia), .y(ADC_RESETn)
);

xci2_buf clk_to_mezokia_buf (
    .a(bb_clk_in), .y(clk_to_mezokia)
);

sync_strobe #(
    .CLK_FREQ_HZ(CLK_FREQ_HZ), .STROBE_FREQ_HZ(SYNC_FREQ_HZ)
) sync_strobe_inst (
    .clk(bb_clk_in), .rst_l(rst_l_internal), .strobe(sync_pulse)
);

dac045a #(
    .CLK_FREQ_HZ(CLK_FREQ_HZ), .SYNC_FREQ_HZ(SYNC_FREQ_HZ)
) dac045a_inst (
    .clk(bb_clk_in), .rst_l(rst_l_internal),
    .cfg_data(cfg_data), .cfg_frame(cfg_frame), .sync_i(sync_pulse),
    .SDO(SDO), .SDI(SDI), .SCK(SCK), .CLRn(), .LDAc(LDAc), .CSn(CSn),
    .adc_capture_request(adc_capture_request)
);

adc733_wrap adc733_inst (
    .bb_clk_in(bb_clk_in), .rst_l(rst_l_internal),
    .sync_i(adc_sync),
    .SCLK(ADC_SCLK), .SDOFS(ADC_SDOFS), .SDO(ADC_SDO),
    .SDIFS(ADC_SDIFS), .SDI(ADC_SDI), .SE(ADC_SE),
    .MCLK(ADC_MCLK), .RESETn(),
    .DATA_O(adc_sample), .RD_EN(adc_rd_en),
    .CHANNEL(adc_channel), .OP_MODE()
);

adc_result_tx adc_result_tx_inst (
    .clk(bb_clk_in), .rst_l(rst_l_internal),
    .sample_data(adc_sample), .sample_channel(adc_channel),
    .sample_valid(adc_rd_en),
    .serial_data(adc_serial_data), .serial_frame(adc_serial_frame)
);

endmodule
