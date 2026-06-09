`timescale 1ns / 1ps

import uvm_pkg::*;
`include "uvm_macros.svh"

interface axi_i2c_if(input logic clk);
    localparam bit [6:0] SLAVE_ADDR = 7'h60;

    logic rstn;

    logic scl;
    tri1  sda;
    logic slave_sda_drive_low;
    logic [7:0] slave_read_data;

    logic [3:0]  awaddr;
    logic [2:0]  awprot;
    logic        awvalid;
    logic        awready;
    logic [31:0] wdata;
    logic [3:0]  wstrb;
    logic        wvalid;
    logic        wready;
    logic [1:0]  bresp;
    logic        bvalid;
    logic        bready;

    logic [3:0]  araddr;
    logic [2:0]  arprot;
    logic        arvalid;
    logic        arready;
    logic [31:0] rdata;
    logic [1:0]  rresp;
    logic        rvalid;
    logic        rready;

    assign sda = slave_sda_drive_low ? 1'b0 : 1'bz;

    clocking drv_cb @(posedge clk);
        default input #1step output #1step;
        output awaddr, awprot, awvalid;
        input  awready;
        output wdata, wstrb, wvalid;
        input  wready;
        input  bresp, bvalid;
        output bready;
        output araddr, arprot, arvalid;
        input  arready;
        input  rdata, rresp, rvalid;
        output rready;
    endclocking

    task automatic init_signals();
        rstn = 1'b0;
        slave_sda_drive_low = 1'b0;
        slave_read_data = 8'h00;

        awaddr  = 4'h0;
        awprot  = 3'h0;
        awvalid = 1'b0;
        wdata   = 32'h0;
        wstrb   = 4'hF;
        wvalid  = 1'b0;
        bready  = 1'b0;

        araddr  = 4'h0;
        arprot  = 3'h0;
        arvalid = 1'b0;
        rready  = 1'b0;
    endtask
endinterface

class axi_i2c_seq_item extends uvm_sequence_item;
    rand bit        is_write;
    rand bit [3:0]  addr;
    rand bit [31:0] wdata;
         bit [31:0] rdata;

    `uvm_object_utils_begin(axi_i2c_seq_item)
        `uvm_field_int(is_write, UVM_DEFAULT)
        `uvm_field_int(addr,     UVM_DEFAULT)
        `uvm_field_int(wdata,    UVM_DEFAULT)
        `uvm_field_int(rdata,    UVM_DEFAULT)
    `uvm_object_utils_end

    function new(string name = "axi_i2c_seq_item");
        super.new(name);
    endfunction
endclass

class i2c_expected_item extends uvm_sequence_item;
    bit [6:0] addr;
    bit       rw;
    bit [7:0] data;
    bit [7:0] axi_rx_data;

    `uvm_object_utils_begin(i2c_expected_item)
        `uvm_field_int(addr,    UVM_DEFAULT)
        `uvm_field_int(rw,      UVM_DEFAULT)
        `uvm_field_int(data,    UVM_DEFAULT)
        `uvm_field_int(axi_rx_data, UVM_DEFAULT)
    `uvm_object_utils_end

    function new(string name = "i2c_expected_item");
        super.new(name);
    endfunction
endclass

class i2c_observed_item extends uvm_sequence_item;
    bit [6:0] addr;
    bit       rw;
    bit [7:0] data;
    bit       addr_ack;
    bit       data_ack;

    `uvm_object_utils_begin(i2c_observed_item)
        `uvm_field_int(addr,       UVM_DEFAULT)
        `uvm_field_int(rw,         UVM_DEFAULT)
        `uvm_field_int(data,       UVM_DEFAULT)
        `uvm_field_int(addr_ack,   UVM_DEFAULT)
        `uvm_field_int(data_ack,   UVM_DEFAULT)
    `uvm_object_utils_end

    function new(string name = "i2c_observed_item");
        super.new(name);
    endfunction
endclass

class axi_i2c_sequencer extends uvm_sequencer #(axi_i2c_seq_item);
    `uvm_component_utils(axi_i2c_sequencer)

    function new(string name = "axi_i2c_sequencer",
                 uvm_component parent = null);
        super.new(name, parent);
    endfunction
endclass

class axi_i2c_driver extends uvm_driver #(axi_i2c_seq_item);
    virtual axi_i2c_if vif;

    `uvm_component_utils(axi_i2c_driver)

    function new(string name = "axi_i2c_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual axi_i2c_if)::get(this, "", "vif", vif)) begin
            `uvm_fatal("AXI_DRV", "virtual interface was not provided")
        end
    endfunction

    task run_phase(uvm_phase phase);
        axi_i2c_seq_item tr;

        vif.init_signals();
        repeat (5) @(posedge vif.clk);
        vif.rstn <= 1'b1;
        repeat (2) @(posedge vif.clk);

        forever begin
            seq_item_port.get_next_item(tr);
            if (tr.is_write) begin
                axi_write(tr.addr, tr.wdata);
            end else begin
                axi_read(tr.addr, tr.rdata);
            end
            seq_item_port.item_done();
        end
    endtask

    task automatic axi_write(input bit [3:0] addr, input bit [31:0] data);
        @(vif.drv_cb);
        vif.drv_cb.awaddr  <= addr;
        vif.drv_cb.awprot  <= 3'h0;
        vif.drv_cb.awvalid <= 1'b1;
        vif.drv_cb.wdata   <= data;
        vif.drv_cb.wstrb   <= 4'hF;
        vif.drv_cb.wvalid  <= 1'b1;
        vif.drv_cb.bready  <= 1'b1;

        do begin
            @(vif.drv_cb);
        end while (!(vif.drv_cb.awready && vif.drv_cb.wready));

        vif.drv_cb.awvalid <= 1'b0;
        vif.drv_cb.wvalid  <= 1'b0;

        while (!vif.drv_cb.bvalid) begin
            @(vif.drv_cb);
        end

        vif.drv_cb.bready <= 1'b0;
        @(vif.drv_cb);
    endtask

    task automatic axi_read(input bit [3:0] addr, output bit [31:0] data);
        @(vif.drv_cb);
        vif.drv_cb.araddr  <= addr;
        vif.drv_cb.arprot  <= 3'h0;
        vif.drv_cb.arvalid <= 1'b1;
        vif.drv_cb.rready  <= 1'b1;

        do begin
            @(vif.drv_cb);
        end while (!vif.drv_cb.arready);

        vif.drv_cb.arvalid <= 1'b0;

        while (!vif.drv_cb.rvalid) begin
            @(vif.drv_cb);
        end

        data = vif.drv_cb.rdata;
        vif.drv_cb.rready <= 1'b0;
        @(vif.drv_cb);
    endtask
endclass

class i2c_monitor extends uvm_monitor;
    virtual axi_i2c_if vif;
    uvm_analysis_port #(i2c_observed_item) ap;

    `uvm_component_utils(i2c_monitor)

    function new(string name = "i2c_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual axi_i2c_if)::get(this, "", "vif", vif)) begin
            `uvm_fatal("I2C_MON", "virtual interface was not provided")
        end
    endfunction

    task automatic wait_start();
        forever begin
            @(negedge vif.sda);
            if ((vif.rstn === 1'b1) && (vif.scl === 1'b1)) begin
                return;
            end
        end
    endtask

    task automatic wait_stop();
        forever begin
            @(posedge vif.sda);
            if ((vif.rstn === 1'b1) && (vif.scl === 1'b1)) begin
                return;
            end
        end
    endtask

    task automatic sample_byte(output bit [7:0] data);
        data = 8'h00;
        for (int bit_idx = 7; bit_idx >= 0; bit_idx--) begin
            @(posedge vif.scl);
            data[bit_idx] = vif.sda;
        end
    endtask

    task automatic sample_ack(output bit ack);
        @(posedge vif.scl);
        ack = (vif.sda === 1'b0);
    endtask

    task run_phase(uvm_phase phase);
        i2c_observed_item obs;
        bit [7:0] addr_byte;

        wait (vif.rstn === 1'b1);

        forever begin
            wait_start();

            obs = i2c_observed_item::type_id::create("obs");

            sample_byte(addr_byte);
            obs.addr = addr_byte[7:1];
            obs.rw   = addr_byte[0];
            sample_ack(obs.addr_ack);

            sample_byte(obs.data);
            sample_ack(obs.data_ack);

            wait_stop();
            ap.write(obs);
        end
    endtask
endclass

class i2c_scoreboard extends uvm_scoreboard;
    uvm_tlm_analysis_fifo #(i2c_expected_item) exp_fifo;
    uvm_tlm_analysis_fifo #(i2c_observed_item) obs_fifo;

    int total_count;
    int pass_count;
    int fail_count;

    covergroup i2c_cg with function sample(
        bit rw,
        bit [7:0] data
    );
        option.per_instance = 1;

        cp_rw: coverpoint rw {
            bins write = {1'b0};
            bins read  = {1'b1};
        }

        cp_data: coverpoint data {
            bins zero = {8'h00};
            bins ff   = {8'hFF};
            bins low  = {[8'h01:8'h3F]};
            bins mid  = {[8'h40:8'hBF]};
            bins high = {[8'hC0:8'hFE]};
        }

        cross_rw_data: cross cp_rw, cp_data;
    endgroup

    `uvm_component_utils(i2c_scoreboard)

    function new(string name = "i2c_scoreboard",
                 uvm_component parent = null);
        super.new(name, parent);
        exp_fifo      = new("exp_fifo", this);
        obs_fifo      = new("obs_fifo", this);
        i2c_cg        = new();
    endfunction

    task run_phase(uvm_phase phase);
        i2c_expected_item exp;
        i2c_observed_item obs;
        bit failed;

        forever begin
            exp_fifo.get(exp);
            obs_fifo.get(obs);

            failed = 1'b0;
            total_count++;

            if (obs.addr !== exp.addr) begin
                failed = 1'b1;
                `uvm_error("I2C_SCB", $sformatf(
                    "Address mismatch expected=0x%02h observed=0x%02h",
                    exp.addr, obs.addr))
            end

            if (obs.rw !== exp.rw) begin
                failed = 1'b1;
                `uvm_error("I2C_SCB", $sformatf(
                    "R/W mismatch expected=%0d observed=%0d",
                    exp.rw, obs.rw))
            end

            if (!obs.addr_ack) begin
                failed = 1'b1;
                `uvm_error("I2C_SCB", "Address ACK was not observed")
            end

            if (exp.rw == 1'b0) begin
                if (obs.data !== exp.data) begin
                    failed = 1'b1;
                    `uvm_error("I2C_SCB", $sformatf(
                        "WRITE data mismatch expected=0x%02h observed=0x%02h",
                        exp.data, obs.data))
                end

                if (!obs.data_ack) begin
                    failed = 1'b1;
                    `uvm_error("I2C_SCB", "WRITE data ACK was not observed")
                end
            end else begin
                if (obs.data !== exp.data) begin
                    failed = 1'b1;
                    `uvm_error("I2C_SCB", $sformatf(
                        "READ bus data mismatch expected=0x%02h observed=0x%02h",
                        exp.data, obs.data))
                end

                if (exp.axi_rx_data !== exp.data) begin
                    failed = 1'b1;
                    `uvm_error("I2C_SCB", $sformatf(
                        "READ AXI rx_data mismatch expected=0x%02h observed=0x%02h",
                        exp.data, exp.axi_rx_data))
                end

                if (obs.data_ack) begin
                    failed = 1'b1;
                    `uvm_error("I2C_SCB",
                               "READ last byte expected master NACK, observed ACK")
                end
            end

            if (!failed) begin
                pass_count++;
                i2c_cg.sample(exp.rw, exp.data);
            end else begin
                fail_count++;
            end
        end
    endtask

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);

        if ((total_count != 0) && (fail_count == 0)) begin
            `uvm_info("I2C_SCB_SUMMARY", $sformatf(
                "FINAL PASS: total=%0d pass=%0d fail=%0d",
                total_count, pass_count, fail_count), UVM_NONE)
        end else begin
            `uvm_error("I2C_SCB_SUMMARY", $sformatf(
                "FINAL FAIL: total=%0d pass=%0d fail=%0d",
                total_count, pass_count, fail_count))
        end

        `uvm_info("I2C_COV", $sformatf(
            "FUNCTIONAL COVERAGE = %0.2f%%", i2c_cg.get_coverage()), UVM_NONE)
    endfunction
endclass

class axi_i2c_agent extends uvm_agent;
    axi_i2c_sequencer sequencer;
    axi_i2c_driver    driver;
    i2c_monitor       monitor;

    `uvm_component_utils(axi_i2c_agent)

    function new(string name = "axi_i2c_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        sequencer = axi_i2c_sequencer::type_id::create("sequencer", this);
        driver    = axi_i2c_driver::type_id::create("driver", this);
        monitor   = i2c_monitor::type_id::create("monitor", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction
endclass

class axi_i2c_env extends uvm_env;
    axi_i2c_agent agent;
    i2c_scoreboard scoreboard;

    `uvm_component_utils(axi_i2c_env)

    function new(string name = "axi_i2c_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent = axi_i2c_agent::type_id::create("agent", this);
        scoreboard = i2c_scoreboard::type_id::create("scoreboard", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agent.monitor.ap.connect(scoreboard.obs_fifo.analysis_export);
    endfunction
endclass

class axi_i2c_base_sequence extends uvm_sequence #(axi_i2c_seq_item);
    localparam bit [3:0] I2C_CTRL   = 4'h0;
    localparam bit [3:0] I2C_TXDATA = 4'h4;
    localparam bit [3:0] I2C_STATUS = 4'h8;

    localparam bit [31:0] CTRL_START = 32'h01;
    localparam bit [31:0] CTRL_WRITE = 32'h02;
    localparam bit [31:0] CTRL_READ  = 32'h04;
    localparam bit [31:0] CTRL_STOP  = 32'h08;
    localparam bit [31:0] CTRL_NACK  = 32'h10;

    localparam bit [6:0] SLAVE_ADDR = 7'h60;
    localparam int RANDOM_TRANSFER_COUNT = 1000;
    localparam int START_WAIT_CYCLES = 1400;
    localparam int BYTE_WAIT_CYCLES  = 9500;
    localparam int STOP_WAIT_CYCLES  = 1400;

    uvm_tlm_analysis_fifo #(i2c_expected_item) exp_fifo;
    virtual axi_i2c_if vif;

    `uvm_object_utils(axi_i2c_base_sequence)

    function new(string name = "axi_i2c_base_sequence");
        super.new(name);
    endfunction

    task body();
        bit       do_read;
        bit [7:0] data;

        if ((exp_fifo == null) || (vif == null)) begin
            `uvm_fatal("AXI_SEQ", "scoreboard fifo or vif was not provided")
        end

        for (int i = 0; i < RANDOM_TRANSFER_COUNT; i++) begin
            do_read = $urandom_range(0, 1);
            data    = $urandom_range(0, 255);

            if (do_read) begin
                do_read_transfer(SLAVE_ADDR, data);
            end else begin
                do_write_transfer(SLAVE_ADDR, data);
            end
        end

        `uvm_info("AXI_SEQ", $sformatf(
            "Random I2C sequence completed: transfers=%0d addr=0x%02h",
            RANDOM_TRANSFER_COUNT, SLAVE_ADDR), UVM_LOW)
    endtask

    task automatic do_write_transfer(input bit [6:0] addr,
                                     input bit [7:0] data);
        i2c_expected_item exp;

        exp = i2c_expected_item::type_id::create("exp");
        exp.addr = addr;
        exp.rw   = 1'b0;
        exp.data = data;
        exp.axi_rx_data = 8'h00;
        exp_fifo.put(exp);

        i2c_start();
        i2c_write_byte({addr, 1'b0});
        i2c_write_byte(data);
        i2c_stop();
    endtask

    task automatic do_read_transfer(input bit [6:0] addr,
                                    input bit [7:0] data);
        i2c_expected_item exp;
        bit [31:0] status;

        exp = i2c_expected_item::type_id::create("exp");
        exp.addr = addr;
        exp.rw   = 1'b1;
        exp.data = data;

        vif.slave_read_data = data;

        i2c_start();
        i2c_write_byte({addr, 1'b1});
        i2c_read_byte(1'b1);
        i2c_stop();

        axi_read(I2C_STATUS, status);
        exp.axi_rx_data = status[15:8];
        exp_fifo.put(exp);
    endtask

    task automatic i2c_start();
        axi_write(I2C_CTRL, CTRL_START);
        axi_write(I2C_CTRL, 32'h0);
        wait_cycles(START_WAIT_CYCLES);
    endtask

    task automatic i2c_write_byte(input bit [7:0] data);
        axi_write(I2C_TXDATA, {24'd0, data});
        axi_write(I2C_CTRL, CTRL_WRITE);
        axi_write(I2C_CTRL, 32'h0);
        wait_cycles(BYTE_WAIT_CYCLES);
    endtask

    task automatic i2c_read_byte(input bit nack);
        axi_write(I2C_CTRL, CTRL_READ | (nack ? CTRL_NACK : 32'h0));
        axi_write(I2C_CTRL, 32'h0);
        wait_cycles(BYTE_WAIT_CYCLES);
    endtask

    task automatic i2c_stop();
        axi_write(I2C_CTRL, CTRL_STOP);
        axi_write(I2C_CTRL, 32'h0);
        wait_cycles(STOP_WAIT_CYCLES);
    endtask

    task automatic wait_cycles(input int unsigned cycles);
        repeat (cycles) begin
            @(posedge vif.clk);
        end
    endtask

    task automatic axi_write(input bit [3:0] addr, input bit [31:0] data);
        axi_i2c_seq_item tr;

        tr = axi_i2c_seq_item::type_id::create("axi_write_tr");
        start_item(tr);
        tr.is_write = 1'b1;
        tr.addr     = addr;
        tr.wdata    = data;
        finish_item(tr);
    endtask

    task automatic axi_read(input bit [3:0] addr, output bit [31:0] data);
        axi_i2c_seq_item tr;

        tr = axi_i2c_seq_item::type_id::create("axi_read_tr");
        start_item(tr);
        tr.is_write = 1'b0;
        tr.addr     = addr;
        finish_item(tr);
        data = tr.rdata;
    endtask
endclass

class axi_i2c_test extends uvm_test;
    axi_i2c_env env;
    virtual axi_i2c_if vif;

    `uvm_component_utils(axi_i2c_test)

    function new(string name = "axi_i2c_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = axi_i2c_env::type_id::create("env", this);
        if (!uvm_config_db#(virtual axi_i2c_if)::get(this, "", "vif", vif)) begin
            `uvm_fatal("AXI_TEST", "virtual interface was not provided")
        end
    endfunction

    task run_phase(uvm_phase phase);
        axi_i2c_base_sequence seq;

        phase.raise_objection(this);

        seq = axi_i2c_base_sequence::type_id::create("seq");
        seq.exp_fifo = env.scoreboard.exp_fifo;
        seq.vif      = vif;
        seq.start(env.agent.sequencer);

        #1000ns;
        phase.drop_objection(this);
    endtask
endclass

module tb_i2c_master;
    localparam bit [6:0] SLAVE_ADDR = 7'h60;

    logic clk;

    axi_i2c_if vif(clk);

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    i2c_master dut (
        .scl(vif.scl),
        .sda(vif.sda),

        .s00_axi_aclk(clk),
        .s00_axi_aresetn(vif.rstn),
        .s00_axi_awaddr(vif.awaddr),
        .s00_axi_awprot(vif.awprot),
        .s00_axi_awvalid(vif.awvalid),
        .s00_axi_awready(vif.awready),
        .s00_axi_wdata(vif.wdata),
        .s00_axi_wstrb(vif.wstrb),
        .s00_axi_wvalid(vif.wvalid),
        .s00_axi_wready(vif.wready),
        .s00_axi_bresp(vif.bresp),
        .s00_axi_bvalid(vif.bvalid),
        .s00_axi_bready(vif.bready),
        .s00_axi_araddr(vif.araddr),
        .s00_axi_arprot(vif.arprot),
        .s00_axi_arvalid(vif.arvalid),
        .s00_axi_arready(vif.arready),
        .s00_axi_rdata(vif.rdata),
        .s00_axi_rresp(vif.rresp),
        .s00_axi_rvalid(vif.rvalid),
        .s00_axi_rready(vif.rready)
    );

    task automatic i2c_wait_start();
        forever begin
            @(negedge vif.sda);
            if ((vif.rstn === 1'b1) && (vif.scl === 1'b1)) begin
                return;
            end
        end
    endtask

    task automatic i2c_wait_stop();
        forever begin
            @(posedge vif.sda);
            if ((vif.rstn === 1'b1) && (vif.scl === 1'b1)) begin
                return;
            end
        end
    endtask

    task automatic i2c_sample_byte(output bit [7:0] data);
        data = 8'h00;
        for (int bit_idx = 7; bit_idx >= 0; bit_idx--) begin
            @(posedge vif.scl);
            data[bit_idx] = vif.sda;
        end
    endtask

    task automatic i2c_drive_ack();
        @(negedge vif.scl);
        vif.slave_sda_drive_low = 1'b1;
        @(posedge vif.scl);
        @(negedge vif.scl);
        vif.slave_sda_drive_low = 1'b0;
    endtask

    task automatic i2c_drive_read_byte(input bit [7:0] data);
        for (int bit_idx = 7; bit_idx >= 0; bit_idx--) begin
            vif.slave_sda_drive_low = ~data[bit_idx];
            @(posedge vif.scl);
            @(negedge vif.scl);
        end

        vif.slave_sda_drive_low = 1'b0;
        @(posedge vif.scl);
        @(negedge vif.scl);
    endtask

    initial begin
        bit [7:0] addr_byte;
        bit [7:0] write_data;

        vif.slave_sda_drive_low = 1'b0;
        wait (vif.rstn === 1'b1);

        forever begin
            i2c_wait_start();
            i2c_sample_byte(addr_byte);

            if (addr_byte[7:1] == SLAVE_ADDR) begin
                i2c_drive_ack();

                if (addr_byte[0] == 1'b0) begin
                    i2c_sample_byte(write_data);
                    i2c_drive_ack();
                end else begin
                    i2c_drive_read_byte(vif.slave_read_data);
                end

                i2c_wait_stop();
            end else begin
                vif.slave_sda_drive_low = 1'b0;
                i2c_wait_stop();
            end
        end
    end

    initial begin
        uvm_config_db#(virtual axi_i2c_if)::set(null, "*", "vif", vif);
        run_test("axi_i2c_test");
    end

    initial begin
        #300ms;
        `uvm_fatal("TB_TIMEOUT", "Simulation timeout")
    end

    initial begin
        $fsdbDumpfile("novas.fsdb");
        $fsdbDumpvars(0, tb_i2c_master, "+all");
    end
endmodule
