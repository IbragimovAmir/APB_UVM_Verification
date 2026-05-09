`ifndef APB_AGENT_SV
`define APB_AGENT_SV

`include "uvm_macros.svh"
import uvm_pkg::*;

class apb_agent extends uvm_agent;
  `uvm_component_utils(apb_agent)

  apb_driver                    driver;
  apb_monitor                   monitor;
  uvm_sequencer#(apb_transaction) seqr;

  function new(string name = "apb_agent", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    monitor = apb_monitor::type_id::create("monitor", this);
    if (get_is_active() == UVM_ACTIVE) begin
      driver = apb_driver::type_id::create("driver", this);
      seqr   = uvm_sequencer#(apb_transaction)::type_id::create("seqr", this);
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (get_is_active() == UVM_ACTIVE) begin
      driver.seq_item_port.connect(seqr.seq_item_export);
    end
  endfunction
endclass

`endif
