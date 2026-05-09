`ifndef APB_TRANSACTION_SV
`define APB_TRANSACTION_SV

`include "uvm_macros.svh"
import uvm_pkg::*;

class apb_transaction extends uvm_sequence_item;
  `uvm_object_utils_begin(apb_transaction)
    rand bit        write;
    rand bit        read;
    rand bit [31:0] paddr;
    rand bit [31:0] pwdata;
    bit [31:0] prdata;
    bit        pready;
    bit        pslverr;
  `uvm_object_utils_end

  function new(string name = "apb_transaction");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf("write=%0b read=%0b paddr=0x%08h pwdata=0x%08h prdata=0x%08h pready=%0b pslverr=%0b",
                     write, read, paddr, pwdata, prdata, pready, pslverr);
  endfunction
endclass

`endif
