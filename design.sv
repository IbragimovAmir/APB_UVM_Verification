////////////////////////////////////////////////////
// FILE 1: design.sv
// DUT + Interface — exactly as provided
////////////////////////////////////////////////////

`timescale 1ns / 1ps

// ===================================================================
//  INTERFACE
// ===================================================================
interface apb_if (input logic PCLK, input logic PRESETn);

    logic        PSEL;
    logic        PENABLE;
    logic        PWRITE;
    logic [31:0] PADDR;
    logic [31:0] PWDATA;
    logic [31:0] PRDATA;
    logic        PREADY;
    logic        PSLVERR;

    // Driver clocking block
    clocking driver_cb @(posedge PCLK);
        default input #1 output #1;
        output PSEL;
        output PENABLE;
        output PWRITE;
        output PADDR;
        output PWDATA;
        input  PRDATA;
        input  PREADY;
        input  PSLVERR;
    endclocking

    // Monitor clocking block
    clocking monitor_cb @(posedge PCLK);
        default input #1 output #1;
        input PSEL;
        input PENABLE;
        input PWRITE;
        input PADDR;
        input PWDATA;
        input PRDATA;
        input PREADY;
        input PSLVERR;
    endclocking

    modport DRIVER  (clocking driver_cb,  input PCLK, input PRESETn);
    modport MONITOR (clocking monitor_cb, input PCLK, input PRESETn);
    modport slave   (input  PSEL, PENABLE, PWRITE, PADDR, PWDATA,
                     output PRDATA, PREADY, PSLVERR,
                     input  PCLK, PRESETn);

endinterface : apb_if

// ===================================================================
//  DUT — APB Slave
// ===================================================================
module apb_slave (apb_if.slave apb);

    logic [31:0] reg_data;

    wire active = apb.PSEL && apb.PENABLE;
    wire write  = active &&  apb.PWRITE;
    wire read   = active && !apb.PWRITE;

    assign apb.PREADY = 1'b1;  // always ready

    always_ff @(posedge apb.PCLK or negedge apb.PRESETn) begin
        if (!apb.PRESETn)
            reg_data <= 32'h0000_0000;
        else if (write && apb.PADDR == 32'h0000_0000)
            reg_data <= apb.PWDATA;
    end

    always_comb begin
        if (read && apb.PADDR == 32'h0000_0000)
            apb.PRDATA = reg_data;
        else
            apb.PRDATA = 32'h0000_0000;
    end

    always_comb begin
        apb.PSLVERR = (active && apb.PADDR != 32'h0000_0000);
    end

endmodule : apb_slave
