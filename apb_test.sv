`ifndef APB_TEST_SV
`define APB_TEST_SV

`include "uvm_macros.svh"
import uvm_pkg::*;

class apb_test extends uvm_test;
  `uvm_component_utils(apb_test)

  apb_env        env;
  apb_generator  gen;

  function new(string name = "apb_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = apb_env::type_id::create("env", this);
    gen = apb_generator::type_id::create("gen", this);
  endfunction

  virtual task run_phase(uvm_run_phase phase);
    phase.raise_objection(this);
    gen.start(env.a.seqr);
    phase.drop_objection(this);
  endtask
endclass

`endif
