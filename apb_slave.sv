`timescale 1ns / 1ps

// Simple APB interface and APB slave module.
// The interface exposes slave/master modports for cleaner connectivity.

interface apb_if (input logic PCLK, input logic PRESETn);
    logic PSEL;
    logic PENABLE;
    logic PWRITE;
    logic [31:0] PADDR;
    logic [31:0] PWDATA;
    logic [31:0] PRDATA;
    logic PREADY;
    logic PSLVERR;

    // Slave-facing view of the APB interface
    modport slave (
        input  PCLK,
        input  PRESETn,
        input  PSEL,
        input  PENABLE,
        input  PWRITE,
        input  PADDR,
        input  PWDATA,
        output PRDATA,
        output PREADY,
        output PSLVERR
    );

    // Master-facing view of the APB interface
    modport master (
        input  PCLK,
        input  PRESETn,
        input  PRDATA,
        input  PREADY,
        input  PSLVERR,
        output PSEL,
        output PENABLE,
        output PWRITE,
        output PADDR,
        output PWDATA
    );
endinterface

module apb_slave (apb_if.slave apb);
    logic [31:0] reg_data;
    wire active = apb.PSEL && apb.PENABLE;
    wire write  = active && apb.PWRITE;
    wire read   = active && !apb.PWRITE;

    assign apb.PREADY = 1'b1; // always ready in this simple example

    always_ff @(posedge apb.PCLK or negedge apb.PRESETn) begin
        if (!apb.PRESETn) begin
            reg_data <= 32'h0000_0000;
        end else if (write && apb.PADDR == 32'h0000_0000) begin
            reg_data <= apb.PWDATA;
        end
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
endmodule
