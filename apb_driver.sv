`ifndef APB_DRIVER_SV
`define APB_DRIVER_SV

`include "uvm_macros.svh"
import uvm_pkg::*;

class apb_driver extends uvm_driver #(apb_transaction);
  `uvm_component_utils(apb_driver)

  virtual apb_if.DRIVER vif;

  function new(string name = "apb_driver", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual apb_if.DRIVER)::get(this, "", "vif", vif))
      `uvm_fatal("APB_DRV", "Unable to retrieve virtual interface vif")
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_transaction tr;
    forever begin
      seq_item_port.get_next_item(tr);
      drive_transaction(tr);
      seq_item_port.item_done();
    end
  endtask

  task drive_transaction(apb_transaction tr);
    // Setup phase
    @(posedge vif.PCLK);
    vif.driver_cb.PSEL    <= 1'b1;
    vif.driver_cb.PWRITE  <= tr.write;
    vif.driver_cb.PADDR   <= tr.paddr;
    vif.driver_cb.PWDATA  <= tr.pwdata;
    vif.driver_cb.PENABLE <= 1'b0;

    // Access phase
    @(posedge vif.PCLK);
    vif.driver_cb.PENABLE <= 1'b1;

    // Wait for PREADY and sample response
    @(posedge vif.PCLK);
    while (!vif.driver_cb.PREADY)
      @(posedge vif.PCLK);

    tr.prdata  = vif.driver_cb.PRDATA;
    tr.pready  = vif.driver_cb.PREADY;
    tr.pslverr = vif.driver_cb.PSLVERR;

    // Return to idle
    @(posedge vif.PCLK);
    vif.driver_cb.PSEL    <= 1'b0;
    vif.driver_cb.PENABLE <= 1'b0;
    vif.driver_cb.PWRITE  <= 1'b0;
    vif.driver_cb.PADDR   <= 32'h0;
    vif.driver_cb.PWDATA  <= 32'h0;
  endtask
endclass

`endif
