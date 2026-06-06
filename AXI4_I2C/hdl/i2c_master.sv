
`timescale 1 ns / 1 ps

module i2c_master #(
    // Users to add parameters here

    // User parameters ends
    // Do not modify the parameters beyond this line


    // Parameters of Axi Slave Bus Interface S00_AXI
    parameter integer C_S00_AXI_DATA_WIDTH = 32,
    parameter integer C_S00_AXI_ADDR_WIDTH = 4
) (
    // Users to add ports here
    output logic scl,
    inout  wire sda,
    // User ports ends
    // Do not modify the ports beyond this line


    // Ports of Axi Slave Bus Interface S00_AXI
    input  wire                                  s00_axi_aclk,
    input  wire                                  s00_axi_aresetn,
    input  wire [    C_S00_AXI_ADDR_WIDTH-1 : 0] s00_axi_awaddr,
    input  wire [                         2 : 0] s00_axi_awprot,
    input  wire                                  s00_axi_awvalid,
    output wire                                  s00_axi_awready,
    input  wire [    C_S00_AXI_DATA_WIDTH-1 : 0] s00_axi_wdata,
    input  wire [(C_S00_AXI_DATA_WIDTH/8)-1 : 0] s00_axi_wstrb,
    input  wire                                  s00_axi_wvalid,
    output wire                                  s00_axi_wready,
    output wire [                         1 : 0] s00_axi_bresp,
    output wire                                  s00_axi_bvalid,
    input  wire                                  s00_axi_bready,
    input  wire [    C_S00_AXI_ADDR_WIDTH-1 : 0] s00_axi_araddr,
    input  wire [                         2 : 0] s00_axi_arprot,
    input  wire                                  s00_axi_arvalid,
    output wire                                  s00_axi_arready,
    output wire [    C_S00_AXI_DATA_WIDTH-1 : 0] s00_axi_rdata,
    output wire [                         1 : 0] s00_axi_rresp,
    output wire                                  s00_axi_rvalid,
    input  wire                                  s00_axi_rready
);
    // I2C Wire
    logic       cmd_start;
    logic       cmd_write;
    logic       cmd_read;
    logic       cmd_stop;
    logic [7:0] tx_data;
    logic       ack_in;
    logic       busy;
    logic       done;
    logic       ack_out;
    logic [7:0] rx_data;

    // Instantiation of Axi Bus Interface S00_AXI
    i2c_master_slave_lite_v1_0_S00_AXI #(
        .C_S_AXI_DATA_WIDTH(C_S00_AXI_DATA_WIDTH),
        .C_S_AXI_ADDR_WIDTH(C_S00_AXI_ADDR_WIDTH)
    ) i2c_master_slave_lite_v1_0_S00_AXI_inst (
        .cmd_start    (cmd_start),
        .cmd_write    (cmd_write),
        .cmd_read     (cmd_read),
        .cmd_stop     (cmd_stop),
        .tx_data      (tx_data),
        .ack_in       (ack_in),
        .busy         (busy),
        .done         (done),
        .ack_out      (ack_out),
        .rx_data      (rx_data),
        .S_AXI_ACLK   (s00_axi_aclk),
        .S_AXI_ARESETN(s00_axi_aresetn),
        .S_AXI_AWADDR (s00_axi_awaddr),
        .S_AXI_AWPROT (s00_axi_awprot),
        .S_AXI_AWVALID(s00_axi_awvalid),
        .S_AXI_AWREADY(s00_axi_awready),
        .S_AXI_WDATA  (s00_axi_wdata),
        .S_AXI_WSTRB  (s00_axi_wstrb),
        .S_AXI_WVALID (s00_axi_wvalid),
        .S_AXI_WREADY (s00_axi_wready),
        .S_AXI_BRESP  (s00_axi_bresp),
        .S_AXI_BVALID (s00_axi_bvalid),
        .S_AXI_BREADY (s00_axi_bready),
        .S_AXI_ARADDR (s00_axi_araddr),
        .S_AXI_ARPROT (s00_axi_arprot),
        .S_AXI_ARVALID(s00_axi_arvalid),
        .S_AXI_ARREADY(s00_axi_arready),
        .S_AXI_RDATA  (s00_axi_rdata),
        .S_AXI_RRESP  (s00_axi_rresp),
        .S_AXI_RVALID (s00_axi_rvalid),
        .S_AXI_RREADY (s00_axi_rready)
    );

    // Add user logic here
    I2C_Master_Core U_I2C_MASTER_CORE (
        .clk      (s00_axi_aclk),
        .rst      (~s00_axi_aresetn),
        .cmd_start(cmd_start),
        .cmd_write(cmd_write),
        .cmd_read (cmd_read),
        .cmd_stop (cmd_stop),
        .tx_data  (tx_data),
        .ack_in   (ack_in),
        .busy     (busy),
        .done     (done),
        .ack_out  (ack_out),
        .rx_data  (rx_data),
        .scl      (scl),
        .sda      (sda)
    );
    // User logic ends

endmodule


module I2C_Master_Core (
    input logic clk,
    input logic rst,

    // Command port
    input logic cmd_start,
    input logic cmd_write,
    input logic cmd_read,
    input logic cmd_stop,
    input logic [7:0] tx_data,
    input logic ack_in,  // Master ACK/NACK after read byte (0: ACK, 1: NACK)

    // Internal output
    output logic busy,
    output logic done,
    output logic ack_out,  // Slave ACK/NACK after write byte (0: ACK, 1: NACK)
    output logic [7:0] rx_data,

    // External I2C port
    output logic scl,  // Serial Clock Line
    inout  wire sda   // Serial Data Line
);

    logic sda_o, sda_i;

    assign sda_i = sda;  // Sample current SDA bus level
    assign sda   = sda_o ? 1'bz : 1'b0; // Open-drain drive (1: release 'Z', 0: drive low)

    i2c_master_core U_I2C_MASTER_CORE (
        .*,
        .sda_o(sda_o),
        .sda_i(sda_i)
    );

endmodule


module i2c_master_core (
    input logic clk,
    input logic rst,

    // Command port
    input logic       cmd_start,
    input logic       cmd_write,
    input logic       cmd_read,
    input logic       cmd_stop,
    input logic [7:0] tx_data,
    // [ack_in] 0: ACK  -> request next byte from slave, 1: NACK -> current byte is the last byte
    input logic       ack_in,

    // Internal output
    output logic       busy,
    output logic       done,
    output logic       ack_out,
    output logic [7:0] rx_data,

    // External I2C port
    output logic scl,
    output logic sda_o,  // SDA open-drain control (1: release 'Z', 0: drive low)
    input logic sda_i  // Current SDA bus level sampled from slave/bus
);

    typedef enum logic [2:0] {
        IDLE,
        START,
        WAIT_CMD,
        DATA,
        DATA_ACK,
        STOP
    } i2c_state_e;
    i2c_state_e state;

    // Internal SCL/SDA control registers
    logic scl_r, sda_r;  // sda_r: 1 = release 'Z', 0 = drive low

    logic [7:0] div_cnt;
    logic       qtr_tick;

    logic [1:0] step;
    logic [7:0] tx_shift_reg, rx_shift_reg;
    logic [2:0] bit_cnt;
    logic
        is_read,
        ack_in_r;  //  ack_in_r: latched ACK/NACK to send after read byte

    assign scl   = scl_r;
    assign sda_o = sda_r;
    assign busy  = (state != IDLE);

    // Quarter-tick generator for 100 kHz I2C SCL (4 ticks per SCL period)
    always_ff @(posedge clk, posedge rst) begin
        if (rst) begin
            div_cnt  <= 0;
            qtr_tick <= 0;
        end else begin
            if (div_cnt == 250 - 1) begin
                div_cnt  <= 0;
                qtr_tick <= 1'b1;
            end else begin
                qtr_tick <= 1'b0;
                div_cnt  <= div_cnt + 1;
            end
        end
    end

    always_ff @(posedge clk, posedge rst) begin
        if (rst) begin
            state        <= IDLE;
            scl_r        <= 1'b1;
            sda_r        <= 1'b1;
            step         <= 1'b0;
            done         <= 1'b0;
            tx_shift_reg <= 8'h0;
            rx_shift_reg <= 8'h0;
            bit_cnt      <= 3'b0;
            ack_out      <= 1'b0;
            rx_data      <= 8'd0;
            is_read      <= 1'b0;
            ack_in_r     <= 1'b0;
        end else begin
            done <= 1'b0;
            case (state)
                IDLE: begin
                    scl_r <= 1'b1;
                    sda_r <= 1'b1;
                    if (cmd_start) begin
                        state <= START;
                        step  <= 1'b0;
                    end
                end

                START: begin
                    if (qtr_tick) begin
                        case (step)
                            2'd0: begin
                                scl_r <= 1'b1;
                                sda_r <= 1'b1;
                                step  <= 2'd1;
                            end

                            2'd1: begin
                                sda_r <= 1'b0;
                                step  <= 2'd2;
                            end

                            2'd2: begin
                                step <= 2'd3;
                            end

                            2'd3: begin
                                scl_r <= 1'b0;
                                step  <= 2'd0;
                                done  <= 1'b1;
                                state <= WAIT_CMD;
                            end
                        endcase
                    end
                end

                WAIT_CMD: begin
                    step <= 0;
                    if (cmd_write) begin
                        tx_shift_reg <= tx_data;
                        bit_cnt      <= 3'd0;
                        is_read      <= 1'b0;
                        state        <= DATA;
                    end else if (cmd_read) begin
                        rx_shift_reg <= 0;
                        bit_cnt      <= 0;
                        is_read      <= 1'b1;
                        ack_in_r     <= ack_in;  // Latch read response
                        state        <= DATA;
                    end else if (cmd_stop) begin
                        state <= STOP;
                    end else if (cmd_start) begin
                        state <= START;
                    end
                end

                DATA: begin
                    if (qtr_tick) begin
                        case (step)
                            2'd0: begin
                                scl_r <= 1'b0;
                                // Read = SDA release 'Z', Write = transmit current bit
                                sda_r <= is_read ? 1'b1 : tx_shift_reg[7];
                                step  <= 2'd1;
                            end

                            2'd1: begin
                                scl_r <= 1'b1;
                                step  <= 2'd2;
                            end

                            2'd2: begin
                                scl_r <= 1'b1;
                                if (is_read) begin
                                    rx_shift_reg <= {rx_shift_reg[6:0], sda_i};
                                end
                                step <= 2'd3;
                            end

                            2'd3: begin
                                scl_r <= 1'b0;
                                if (!is_read) begin
                                    // Shift TX data
                                    tx_shift_reg <= {tx_shift_reg[6:0], 1'b0};
                                end
                                step <= 2'd0;
                                if (bit_cnt == 7) begin
                                    state <= DATA_ACK;
                                end else begin
                                    bit_cnt <= bit_cnt + 1'b1;
                                end
                            end
                        endcase
                    end
                end

                DATA_ACK: begin
                    if (qtr_tick) begin
                        case (step)
                            2'd0: begin
                                scl_r <= 1'b0;
                                if (is_read) begin
                                    sda_r <= ack_in_r;  // Read: send ACK(0) or NACK(1) to slave
                                end else begin
                                    sda_r <= 1'b1;  //  Write: release SDA 'Z' so slave can drive ACK/NACK
                                end
                                step <= 2'd1;
                            end

                            2'd1: begin
                                scl_r <= 1'b1;
                                step  <= 2'd2;
                            end

                            2'd2: begin
                                scl_r <= 1'b1;
                                if (!is_read) begin  //  Write: receive ACK/NACK from slave
                                    ack_out <= sda_i;  // Sample slave response (0: ACK, 1: NACK)
                                end
                                if (is_read) begin
                                    rx_data <= rx_shift_reg;
                                end
                                step <= 2'd3;
                            end

                            2'd3: begin
                                scl_r <= 1'b0;
                                done  <= 1'b1;
                                step  <= 2'd0;
                                state <= WAIT_CMD;
                            end
                        endcase
                    end
                end

                STOP: begin
                    if (qtr_tick) begin
                        case (step)
                            2'd0: begin
                                scl_r <= 1'b0;
                                sda_r <= 1'b0;
                                step  <= 2'd1;
                            end
                            2'd1: begin
                                scl_r <= 1'b1;
                                step  <= 2'd2;
                            end
                            2'd2: begin
                                sda_r <= 1'b1;
                                step  <= 2'd3;
                            end
                            2'd3: begin
                                step  <= 2'd0;
                                done  <= 1'b1;
                                state <= IDLE;
                            end
                            default: begin
                                state <= IDLE;
                            end
                        endcase
                    end
                end
            endcase
        end
    end

endmodule
