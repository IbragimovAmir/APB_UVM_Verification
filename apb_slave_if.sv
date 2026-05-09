interface apb_if (input logic PCLK, input logic PRESETn);

    // APB signals
    logic        PSEL;
    logic        PENABLE;
    logic        PWRITE;
    logic [31:0] PADDR;
    logic [31:0] PWDATA;
    logic [31:0] PRDATA;
    logic        PREADY;
    logic        PSLVERR;

    // -------------------------------------
    // Clocking block — Driver's perspective
    // -------------------------------------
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

    // -------------------------------------
    // Clocking block — Monitor's perspective
    // -------------------------------------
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

    // Modports
    modport DRIVER  (clocking driver_cb,  input PCLK, input PRESETn);
    modport MONITOR (clocking monitor_cb, input PCLK, input PRESETn);

endinterface