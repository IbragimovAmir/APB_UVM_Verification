`ifndef APB_SEQUENCES_SV
`define APB_SEQUENCES_SV

`include "uvm_macros.svh"
import uvm_pkg::*;

class apb_generator extends uvm_sequence#(apb_transaction);
  `uvm_object_utils(apb_generator)

  rand int unsigned num_items = 20;

  function new(string name = "apb_generator");
    super.new(name);
  endfunction

  virtual task body();
    apb_transaction tr;
    repeat (num_items) begin
      tr = apb_transaction::type_id::create("tr");
      assert(tr.randomize() with {
        write + read == 1;
        paddr dist { 32'h0 :/ 80, 32'h4 :/ 20 };
      });
      if (!tr.write)
        tr.pwdata = '0;
      start_item(tr);
      finish_item(tr);
    end
  endtask
endclass

`endif
