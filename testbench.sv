////////////////////////////////////////////////////
// FILE 2: testbench.sv
// UVM environment for the provided APB slave DUT
// transaction → sequences → driver → monitor →
// scoreboard → agent → env → tests → tb top
////////////////////////////////////////////////////

`timescale 1ns / 1ps
`include "uvm_macros.svh"
import uvm_pkg::*;

// ===================================================================
//  TRANSACTION
// ===================================================================
class apb_transaction extends uvm_sequence_item;

    // Stimulus fields
    rand bit        pwrite;
    rand bit [31:0] paddr;
    rand bit [31:0] pwdata;

    // Response fields (filled by monitor)
    bit [31:0] prdata;
    bit        pready;
    bit        pslverr;

    // -------------------------------------------------------
    // Constraints
    // -------------------------------------------------------
    // Only valid address is 0x0; allow some invalid to test PSLVERR
    rand bit addr_err;
    constraint addr_err_dist_c { addr_err dist { 0 := 80, 1 := 20 }; }
    constraint addr_c {
        if (!addr_err) paddr == 32'h0000_0000;
        else           paddr inside { 32'h4, 32'h8, 32'hFF, 32'hDEAD_BEEF };
    }

    function new(string name = "apb_transaction");
        super.new(name);
    endfunction

    `uvm_object_utils_begin(apb_transaction)
        `uvm_field_int(pwrite,  UVM_DEFAULT)
        `uvm_field_int(paddr,   UVM_DEFAULT)
        `uvm_field_int(pwdata,  UVM_DEFAULT)
        `uvm_field_int(prdata,  UVM_DEFAULT)
        `uvm_field_int(pready,  UVM_DEFAULT)
        `uvm_field_int(pslverr, UVM_DEFAULT)
    `uvm_object_utils_end

    function string convert2string();
        if (pwrite)
            return $sformatf("WRITE addr=0x%08h wdata=0x%08h | PSLVERR=%0b",
                             paddr, pwdata, pslverr);
        else
            return $sformatf("READ  addr=0x%08h rdata=0x%08h | PSLVERR=%0b",
                             paddr, prdata, pslverr);
    endfunction

endclass : apb_transaction


// ===================================================================
//  SEQUENCES
// ===================================================================

// -------------------------------------------------------------------
// Base sequence — write/read helper tasks
// -------------------------------------------------------------------
class apb_base_seq extends uvm_sequence #(apb_transaction);
    `uvm_object_utils(apb_base_seq)

    function new(string name = "apb_base_seq");
        super.new(name);
    endfunction

    task do_write(bit [31:0] addr, bit [31:0] data);
        apb_transaction t = apb_transaction::type_id::create("wr");
        t.pwrite = 1'b1;
        t.paddr  = addr;
        t.pwdata = data;
        start_item(t);
        finish_item(t);
        `uvm_info("SEQ", $sformatf("Write addr=0x%08h data=0x%08h", addr, data), UVM_MEDIUM)
    endtask

    task do_read(bit [31:0] addr);
        apb_transaction t = apb_transaction::type_id::create("rd");
        t.pwrite = 1'b0;
        t.paddr  = addr;
        t.pwdata = 32'h0;
        start_item(t);
        finish_item(t);
        `uvm_info("SEQ", $sformatf("Read  addr=0x%08h", addr), UVM_MEDIUM)
    endtask

endclass : apb_base_seq

// -------------------------------------------------------------------
// Write-Read sequence
// Writes a value to address 0x0 then reads it back
// -------------------------------------------------------------------
class apb_write_read_seq extends apb_base_seq;
    `uvm_object_utils(apb_write_read_seq)

    function new(string name = "apb_write_read_seq");
        super.new(name);
    endfunction

    virtual task body();
        `uvm_info("SEQ", "=== Write-Read Sequence ===", UVM_LOW)
        do_write(32'h0, 32'hDEAD_BEEF);
        do_read (32'h0);

        do_write(32'h0, 32'hA5A5_A5A5);
        do_read (32'h0);

        do_write(32'h0, 32'h0000_0001);
        do_read (32'h0);

        // Write 0 and verify reset-like state
        do_write(32'h0, 32'h0000_0000);
        do_read (32'h0);
    endtask

endclass : apb_write_read_seq

// -------------------------------------------------------------------
// Error sequence
// Accesses invalid addresses to trigger PSLVERR
// -------------------------------------------------------------------
class apb_error_seq extends apb_base_seq;
    `uvm_object_utils(apb_error_seq)

    function new(string name = "apb_error_seq");
        super.new(name);
    endfunction

    virtual task body();
        `uvm_info("SEQ", "=== Error Sequence (invalid addresses) ===", UVM_LOW)
        do_write(32'h4,         32'hDEAD_DEAD);  // invalid → PSLVERR
        do_read (32'h4);                          // invalid → PSLVERR
        do_write(32'hFF,        32'hBAD0_0BAD);  // invalid → PSLVERR
        do_read (32'hFF);                         // invalid → PSLVERR
        do_write(32'hDEAD_BEEF, 32'h1234_5678);  // invalid → PSLVERR
        do_read (32'hDEAD_BEEF);                  // invalid → PSLVERR
    endtask

endclass : apb_error_seq

// -------------------------------------------------------------------
// Reset sequence
// Verifies that after reset, reg_data reads back as 0
// -------------------------------------------------------------------
class apb_reset_seq extends apb_base_seq;
    `uvm_object_utils(apb_reset_seq)

    function new(string name = "apb_reset_seq");
        super.new(name);
    endfunction

    virtual task body();
        `uvm_info("SEQ", "=== Reset Check Sequence ===", UVM_LOW)
        // Read immediately after reset — expect 0
        do_read(32'h0);
    endtask

endclass : apb_reset_seq

// -------------------------------------------------------------------
// Random sequence
// -------------------------------------------------------------------
class apb_random_seq extends apb_base_seq;
    `uvm_object_utils(apb_random_seq)

    int unsigned num_txns = 20;

    function new(string name = "apb_random_seq");
        super.new(name);
    endfunction

    virtual task body();
        apb_transaction t;
        `uvm_info("SEQ", "=== Random Sequence ===", UVM_LOW)
        repeat (num_txns) begin
            t = apb_transaction::type_id::create("t");
            assert(t.randomize()) else `uvm_fatal("SEQ", "Randomization failed");
            start_item(t);
            finish_item(t);
        end
    endtask

endclass : apb_random_seq

// -------------------------------------------------------------------
// Back-to-back sequence
// Issues writes and reads with no idle cycles between transfers
// -------------------------------------------------------------------
class apb_back2back_seq extends apb_base_seq;
    `uvm_object_utils(apb_back2back_seq)

    function new(string name = "apb_back2back_seq");
        super.new(name);
    endfunction

    virtual task body();
        `uvm_info("SEQ", "=== Back-to-Back Sequence ===", UVM_LOW)
        // Four consecutive writes with no gaps
        do_write(32'h0, 32'h1111_1111);
        do_write(32'h0, 32'h2222_2222);
        do_write(32'h0, 32'h3333_3333);
        do_write(32'h0, 32'h4444_4444);
        // Immediate read — last write should be visible
        do_read(32'h0);
        // Interleaved write-read-write-read with no idle
        do_write(32'h0, 32'hAAAA_BBBB);
        do_read (32'h0);
        do_write(32'h0, 32'hCCCC_DDDD);
        do_read (32'h0);
    endtask

endclass : apb_back2back_seq

// -------------------------------------------------------------------
// Boundary data sequence
// Writes corner-case bit patterns and reads each back
// -------------------------------------------------------------------
class apb_boundary_data_seq extends apb_base_seq;
    `uvm_object_utils(apb_boundary_data_seq)

    function new(string name = "apb_boundary_data_seq");
        super.new(name);
    endfunction

    virtual task body();
        `uvm_info("SEQ", "=== Boundary Data Sequence ===", UVM_LOW)
        do_write(32'h0, 32'hFFFF_FFFF); do_read(32'h0);  // all ones
        do_write(32'h0, 32'h0000_0000); do_read(32'h0);  // all zeros
        do_write(32'h0, 32'h5555_5555); do_read(32'h0);  // alternating 0101
        do_write(32'h0, 32'hAAAA_AAAA); do_read(32'h0);  // alternating 1010
        do_write(32'h0, 32'h0000_0001); do_read(32'h0);  // LSB only
        do_write(32'h0, 32'h8000_0000); do_read(32'h0);  // MSB only
    endtask

endclass : apb_boundary_data_seq


// ===================================================================
//  DRIVER
//  Drives the APB master state machine:
//  IDLE → SETUP (PSEL=1, PENABLE=0) → ACCESS (PENABLE=1) → IDLE
// ===================================================================
class apb_driver extends uvm_driver #(apb_transaction);
    `uvm_component_utils(apb_driver)

    virtual apb_if vif;

    function new(string name = "apb_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual apb_if)::get(this, "", "vif", vif))
            `uvm_fatal("DRV", "Cannot get virtual interface from config_db")
    endfunction

    virtual task run_phase(uvm_phase phase);
        apb_transaction tc;
        idle_bus();

        forever begin
            seq_item_port.get_next_item(tc);
            drive_transfer(tc);
            seq_item_port.item_done();
        end
    endtask

    // Put bus in idle state
    task idle_bus();
        vif.driver_cb.PSEL    <= 1'b0;
        vif.driver_cb.PENABLE <= 1'b0;
        vif.driver_cb.PWRITE  <= 1'b0;
        vif.driver_cb.PADDR   <= 32'h0;
        vif.driver_cb.PWDATA  <= 32'h0;
    endtask

    // Full APB transfer: SETUP → ACCESS → IDLE
    task drive_transfer(apb_transaction tc);

        // ---- SETUP phase ----
        @(vif.driver_cb);
        vif.driver_cb.PSEL    <= 1'b1;
        vif.driver_cb.PENABLE <= 1'b0;
        vif.driver_cb.PWRITE  <= tc.pwrite;
        vif.driver_cb.PADDR   <= tc.paddr;
        vif.driver_cb.PWDATA  <= tc.pwdata;

        `uvm_info("DRV", $sformatf("SETUP  %s addr=0x%08h",
            tc.pwrite ? "WRITE" : "READ", tc.paddr), UVM_HIGH)

        // ---- ACCESS phase ----
        @(vif.driver_cb);
        vif.driver_cb.PENABLE <= 1'b1;

        // Wait for PREADY (handles wait states if any)
        @(vif.driver_cb);
        while (!vif.driver_cb.PREADY) begin
            `uvm_info("DRV", "Wait state — PREADY=0", UVM_HIGH)
            @(vif.driver_cb);
        end

        // Capture response into transaction
        tc.prdata  = vif.driver_cb.PRDATA;
        tc.pready  = vif.driver_cb.PREADY;
        tc.pslverr = vif.driver_cb.PSLVERR;

        `uvm_info("DRV", $sformatf("ACCESS %s addr=0x%08h rdata=0x%08h PSLVERR=%0b",
            tc.pwrite ? "WRITE" : "READ",
            tc.paddr, tc.prdata, tc.pslverr), UVM_MEDIUM)

        // ---- IDLE ----
        @(vif.driver_cb);
        idle_bus();

    endtask

endclass : apb_driver


// ===================================================================
//  MONITOR
//  Samples the bus at the end of the ACCESS phase (PSEL+PENABLE+PREADY)
// ===================================================================
class apb_monitor extends uvm_monitor;
    `uvm_component_utils(apb_monitor)

    virtual apb_if             vif;
    uvm_analysis_port #(apb_transaction) ap;

    function new(string name = "apb_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual apb_if)::get(this, "", "vif", vif))
            `uvm_fatal("MON", "Cannot get virtual interface from config_db")
    endfunction

    virtual task run_phase(uvm_phase phase);
        apb_transaction t;
        forever begin
            // Wait for a completed ACCESS phase
            @(vif.monitor_cb);
            if (vif.monitor_cb.PSEL    &&
                vif.monitor_cb.PENABLE &&
                vif.monitor_cb.PREADY) begin

                t = apb_transaction::type_id::create("mon_t");

                t.pwrite  = vif.monitor_cb.PWRITE;
                t.paddr   = vif.monitor_cb.PADDR;
                t.pwdata  = vif.monitor_cb.PWDATA;
                t.prdata  = vif.monitor_cb.PRDATA;
                t.pready  = vif.monitor_cb.PREADY;
                t.pslverr = vif.monitor_cb.PSLVERR;

                `uvm_info("MON", $sformatf("Captured: %s", t.convert2string()), UVM_MEDIUM)
                ap.write(t);
            end
        end
    endtask

endclass : apb_monitor


// ===================================================================
//  SCOREBOARD
//  Reference model: one 32-bit register at address 0x0
// ===================================================================
class apb_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(apb_scoreboard)

    uvm_analysis_imp #(apb_transaction, apb_scoreboard) recv;

    // Shadow register
    logic [31:0] shadow_reg;

    int unsigned pass_cnt;
    int unsigned fail_cnt;

    function new(string name = "apb_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        recv      = new("recv", this);
        shadow_reg = 32'h0;
        pass_cnt   = 0;
        fail_cnt   = 0;
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        shadow_reg = 32'h0;
    endfunction

    virtual function void write(input apb_transaction t);
        bit   exp_pslverr;
        logic [31:0] exp_prdata;

        `uvm_info("SCO", $sformatf("Checking: %s", t.convert2string()), UVM_MEDIUM)

        // -------------------------------------------------------
        // Expected PSLVERR: any address other than 0x0
        // -------------------------------------------------------
        exp_pslverr = (t.paddr != 32'h0000_0000);

        if (t.pslverr !== exp_pslverr) begin
            `uvm_error("SCO", $sformatf(
                "PSLVERR FAIL addr=0x%08h : got=%0b exp=%0b",
                t.paddr, t.pslverr, exp_pslverr))
            fail_cnt++;
        end else begin
            `uvm_info("SCO", $sformatf(
                "PSLVERR PASS addr=0x%08h : PSLVERR=%0b", t.paddr, t.pslverr), UVM_LOW)
            pass_cnt++;
        end

        // -------------------------------------------------------
        // No further checks if error transfer
        // -------------------------------------------------------
        if (exp_pslverr) return;

        if (t.pwrite) begin
            // ---- WRITE: update shadow register ----
            shadow_reg = t.pwdata;
            `uvm_info("SCO", $sformatf(
                "WRITE  addr=0x%08h data=0x%08h → shadow=0x%08h",
                t.paddr, t.pwdata, shadow_reg), UVM_LOW)

        end else begin
            // ---- READ: check PRDATA against shadow ----
            exp_prdata = shadow_reg;

            if (t.prdata === exp_prdata) begin
                `uvm_info("SCO", $sformatf(
                    "READ   PASS addr=0x%08h : got=0x%08h exp=0x%08h",
                    t.paddr, t.prdata, exp_prdata), UVM_LOW)
                pass_cnt++;
            end else begin
                `uvm_error("SCO", $sformatf(
                    "READ   FAIL addr=0x%08h : got=0x%08h exp=0x%08h",
                    t.paddr, t.prdata, exp_prdata))
                fail_cnt++;
            end
        end

    endfunction

    virtual function void report_phase(uvm_phase phase);
        `uvm_info("SCO", $sformatf(
            "\n\n========================================\n  APB SCOREBOARD SUMMARY\n  PASSED : %0d\n  FAILED : %0d\n========================================\n",
            pass_cnt, fail_cnt), UVM_NONE)
        if (fail_cnt > 0)
            `uvm_error("SCO", "*** VERIFICATION FAILED ***")
        else
            `uvm_info("SCO",  "*** VERIFICATION PASSED ***", UVM_NONE)
    endfunction

endclass : apb_scoreboard


// ===================================================================
//  AGENT
// ===================================================================
class apb_agent extends uvm_agent;
    `uvm_component_utils(apb_agent)

    apb_driver                       drv;
    apb_monitor                      mon;
    uvm_sequencer #(apb_transaction) seqr;

    function new(string name = "apb_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        drv  = apb_driver ::type_id::create("drv",  this);
        mon  = apb_monitor::type_id::create("mon",  this);
        seqr = uvm_sequencer #(apb_transaction)::type_id::create("seqr", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(seqr.seq_item_export);
    endfunction

endclass : apb_agent


// ===================================================================
//  ENVIRONMENT
// ===================================================================
class apb_env extends uvm_env;
    `uvm_component_utils(apb_env)

    apb_agent      agent;
    apb_scoreboard scoreboard;

    function new(string name = "apb_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent      = apb_agent     ::type_id::create("agent",      this);
        scoreboard = apb_scoreboard::type_id::create("scoreboard", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agent.mon.ap.connect(scoreboard.recv);
    endfunction

endclass : apb_env


// ===================================================================
//  TESTS
// ===================================================================

// Base test
class apb_base_test extends uvm_test;
    `uvm_component_utils(apb_base_test)
    apb_env env;

    function new(string name = "apb_base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = apb_env::type_id::create("env", this);
    endfunction

    virtual function void end_of_elaboration_phase(uvm_phase phase);
        uvm_top.print_topology();
    endfunction
endclass

// -------------------------------------------------------------------
// Full regression: reset check → write/read → error → random
// -------------------------------------------------------------------
class apb_full_test extends apb_base_test;
    `uvm_component_utils(apb_full_test)

    function new(string name = "apb_full_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
        apb_reset_seq         rst_seq;
        apb_write_read_seq    wr_seq;
        apb_error_seq         err_seq;
        apb_random_seq        rnd_seq;
        apb_back2back_seq     b2b_seq;
        apb_boundary_data_seq bnd_seq;

        phase.raise_objection(this);
        `uvm_info("TEST", "=== APB Full Regression Test ===", UVM_NONE)

        rst_seq = apb_reset_seq        ::type_id::create("rst_seq");
        wr_seq  = apb_write_read_seq   ::type_id::create("wr_seq");
        err_seq = apb_error_seq        ::type_id::create("err_seq");
        rnd_seq = apb_random_seq       ::type_id::create("rnd_seq");
        b2b_seq = apb_back2back_seq    ::type_id::create("b2b_seq");
        bnd_seq = apb_boundary_data_seq::type_id::create("bnd_seq");
        rnd_seq.num_txns = 20;

        rst_seq.start(env.agent.seqr);
        wr_seq .start(env.agent.seqr);
        err_seq.start(env.agent.seqr);
        b2b_seq.start(env.agent.seqr);
        bnd_seq.start(env.agent.seqr);
        rnd_seq.start(env.agent.seqr);

        #200;
        phase.drop_objection(this);
    endtask
endclass

// -------------------------------------------------------------------
// Write-Read only
// -------------------------------------------------------------------
class apb_wr_test extends apb_base_test;
    `uvm_component_utils(apb_wr_test)

    function new(string name = "apb_wr_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
        apb_write_read_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== APB Write-Read Test ===", UVM_NONE)
        seq = apb_write_read_seq::type_id::create("seq");
        seq.start(env.agent.seqr);
        #50;
        phase.drop_objection(this);
    endtask
endclass

// -------------------------------------------------------------------
// Error / PSLVERR only
// -------------------------------------------------------------------
class apb_error_test extends apb_base_test;
    `uvm_component_utils(apb_error_test)

    function new(string name = "apb_error_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
        apb_error_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== APB Error Test ===", UVM_NONE)
        seq = apb_error_seq::type_id::create("seq");
        seq.start(env.agent.seqr);
        #50;
        phase.drop_objection(this);
    endtask
endclass

// -------------------------------------------------------------------
// Back-to-back transfers
// -------------------------------------------------------------------
class apb_back2back_test extends apb_base_test;
    `uvm_component_utils(apb_back2back_test)

    function new(string name = "apb_back2back_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
        apb_back2back_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== APB Back-to-Back Test ===", UVM_NONE)
        seq = apb_back2back_seq::type_id::create("seq");
        seq.start(env.agent.seqr);
        #50;
        phase.drop_objection(this);
    endtask
endclass

// -------------------------------------------------------------------
// Boundary data values
// -------------------------------------------------------------------
class apb_boundary_data_test extends apb_base_test;
    `uvm_component_utils(apb_boundary_data_test)

    function new(string name = "apb_boundary_data_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
        apb_boundary_data_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== APB Boundary Data Test ===", UVM_NONE)
        seq = apb_boundary_data_seq::type_id::create("seq");
        seq.start(env.agent.seqr);
        #50;
        phase.drop_objection(this);
    endtask
endclass

// -------------------------------------------------------------------
// Random only
// -------------------------------------------------------------------
class apb_random_test extends apb_base_test;
    `uvm_component_utils(apb_random_test)

    function new(string name = "apb_random_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
        apb_random_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== APB Random Test ===", UVM_NONE)
        seq = apb_random_seq::type_id::create("seq");
        seq.num_txns = 30;
        seq.start(env.agent.seqr);
        #100;
        phase.drop_objection(this);
    endtask
endclass


// ===================================================================
//  TOP-LEVEL TESTBENCH MODULE
// ===================================================================
module tb;

    // Clock and reset
    logic PCLK;
    logic PRESETn;

    initial PCLK = 0;
    always #5 PCLK = ~PCLK;  // 100 MHz

    // Interface — PCLK and PRESETn are top-level ports
    apb_if dut_if (.PCLK(PCLK), .PRESETn(PRESETn));

    // DUT — uses modport slave
    apb_slave dut (.apb(dut_if));

    // Reset generation
    initial begin
        PRESETn = 1'b0;
        repeat(5) @(posedge PCLK);
        PRESETn = 1'b1;
    end

    // Waveform dump
    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb);
    end

    // UVM config + run
    initial begin
        uvm_config_db #(virtual apb_if)::set(
            null, "uvm_test_top.env.agent.*", "vif", dut_if);
        run_test("apb_full_test");
    end

endmodule : tb
