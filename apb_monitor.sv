`ifndef APB_MONITOR_SV
`define APB_MONITOR_SV

`include "uvm_macros.svh"
import uvm_pkg::*;

class apb_monitor extends uvm_monitor;
  `uvm_component_utils(apb_monitor)

  virtual apb_if.MONITOR vif;
  uvm_analysis_port#(apb_transaction) send;

  function new(string name = "apb_monitor", uvm_component parent = null);
    super.new(name, parent);
    send = new("send", this);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual apb_if.MONITOR)::get(this, "", "vif", vif))
      `uvm_fatal("APB_MON", "Unable to retrieve virtual interface vif")
  endfunction

  virtual task run_phase(uvm_run_phase phase);
    apb_transaction tr;
    forever begin
      @(posedge vif.PCLK);
      if (vif.monitor_cb.PSEL && vif.monitor_cb.PENABLE) begin
        tr = apb_transaction::type_id::create("tr");
        tr.write   = vif.monitor_cb.PWRITE;
        tr.read    = !vif.monitor_cb.PWRITE;
        tr.paddr   = vif.monitor_cb.PADDR;
        tr.pwdata  = vif.monitor_cb.PWDATA;
        tr.prdata  = vif.monitor_cb.PRDATA;
        tr.pready  = vif.monitor_cb.PREADY;
        tr.pslverr = vif.monitor_cb.PSLVERR;
        send.write(tr);
        `uvm_debug("APB_MON", $sformatf("MON: %s", tr.convert2string()), UVM_LOW);
      end
    end
  endtask
endclass

`endif
