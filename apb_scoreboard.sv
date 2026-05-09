`ifndef APB_SCOREBOARD_SV
`define APB_SCOREBOARD_SV

`include "uvm_macros.svh"
import uvm_pkg::*;

class apb_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(apb_scoreboard)

  uvm_analysis_imp#(apb_transaction, apb_scoreboard) recv;
  bit [31:0] expected_reg;
  int unsigned num_matches;
  int unsigned num_mismatches;

  function new(string name = "apb_scoreboard", uvm_component parent = null);
    super.new(name, parent);
    recv = new("recv", this);
    expected_reg = 32'h0;
    num_matches = 0;
    num_mismatches = 0;
  endfunction

  virtual function void write(input apb_transaction tr);
    if (tr.write) begin
      if (tr.paddr == 32'h0) begin
        if (tr.pslverr) begin
          num_mismatches++;
          `uvm_error("SB", $sformatf("WRITE asserted PSLVERR for valid addr 0x%08h", tr.paddr));
        end else begin
          expected_reg = tr.pwdata;
          `uvm_info("SB", $sformatf("MODEL WRITE: addr=0x%08h data=0x%08h", tr.paddr, tr.pwdata), UVM_LOW);
        end
      end else begin
        if (!tr.pslverr) begin
          num_mismatches++;
          `uvm_error("SB", $sformatf("WRITE invalid addr 0x%08h but PSLVERR not asserted", tr.paddr));
        end
      end
    end else if (tr.read) begin
      if (tr.paddr == 32'h0) begin
        if (tr.pslverr) begin
          num_mismatches++;
          `uvm_error("SB", $sformatf("READ asserted PSLVERR for valid addr 0x%08h", tr.paddr));
        end else if (tr.prdata !== expected_reg) begin
          num_mismatches++;
          `uvm_error("SB", $sformatf("READ DATA MISMATCH: expected=0x%08h got=0x%08h", expected_reg, tr.prdata));
        end else begin
          num_matches++;
          `uvm_info("SB", $sformatf("READ MATCH: 0x%08h", tr.prdata), UVM_LOW);
        end
      end else begin
        if (!tr.pslverr) begin
          num_mismatches++;
          `uvm_error("SB", $sformatf("READ invalid addr 0x%08h but PSLVERR not asserted", tr.paddr));
        end
      end
    end
  endfunction

  virtual function void report_phase(uvm_report_phase phase);
    super.report_phase(phase);
    `uvm_info("SB", $sformatf("Scoreboard: %0d matched, %0d mismatches", num_matches, num_mismatches), UVM_MEDIUM);
    if (num_mismatches == 0)
      `uvm_info("SB", "TEST PASSED", UVM_LOW);
    else
      `uvm_error("SB", "TEST FAILED");
  endfunction
endclass

`endif
