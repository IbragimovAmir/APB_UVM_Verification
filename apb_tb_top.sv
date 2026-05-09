`timescale 1ns / 1ps

`include "uvm_macros.svh"
import uvm_pkg::*;

`include "apb_slave_if.sv"
`include "apb_slave.sv"
`include "apb_transaction.sv"
`include "apb_driver.sv"
`include "apb_monitor.sv"
`include "apb_agent.sv"
`include "apb_scoreboard.sv"
`include "apb_env.sv"
`include "apb_sequences.sv"
`include "apb_test.sv"

module apb_tb_top;
  bit clk;
  bit rstn;

  // Clock generation
  initial begin
    clk = 1'b0;
    forever #5ns clk = ~clk;
  end

  // Reset generation
  initial begin
    rstn = 1'b0;
    repeat (5) @(posedge clk);
    rstn = 1'b1;
  end

  // Interface and DUT instantiation
  apb_if apb_bus(.PCLK(clk), .PRESETn(rstn));
  apb_slave dut(.apb(apb_bus.slave));

  initial begin
    uvm_config_db#(virtual apb_if.DRIVER)::set(null, "uvm_test_top.*", "vif", apb_bus.DRIVER);
    uvm_config_db#(virtual apb_if.MONITOR)::set(null, "uvm_test_top.*", "vif", apb_bus.MONITOR);
    run_test("apb_test");
  end
endmodule
