// =============================================================================
// dsss_32_controller_tb.v
// Self-checking simulation testbench.
//
// Verifies transmit handshakes and receive decoding for all 16 symbols.
//
// Organization  : Bangalore Institute of Technology
// Collaboration : In Collaboration with Banashree Semiconductors
// Authors       : Seema, Dr. Narendra C P, Chandra Mohan U
// =============================================================================

`timescale 1ns/1ps

module tb_dsss_32_controller;

    reg clk;
    reg rst_n;

    // TX inputs
    reg tx_start;
    reg [3:0] tx_symbol;
    reg tx_chip_ready;

    wire tx_ready;
    wire tx_chip;
    wire tx_chip_valid;
    wire tx_done;

    // RX inputs
    reg rx_start;
    reg rx_stop;
    reg rx_chip;
    reg rx_chip_valid;
    reg [5:0] match_threshold;

    // RX outputs
    wire [3:0] rx_symbol;
    wire [5:0] rx_match_count;
    wire signed [6:0] rx_correlation;
    wire rx_detect;
    wire rx_symbol_valid;

    integer symbol_num;
    integer errors;

    reg [31:0] expected_code;

    // ------------------------------------------------
    // DUT INSTANTIATION
    // ------------------------------------------------

    dsss_32_controller DUT (
        .clk(clk),
        .rst_n(rst_n),

        .tx_start(tx_start),
        .tx_symbol(tx_symbol),
        .tx_ready(tx_ready),
        .tx_chip(tx_chip),
        .tx_chip_valid(tx_chip_valid),
        .tx_chip_ready(tx_chip_ready),
        .tx_done(tx_done),

        .rx_start(rx_start),
        .rx_stop(rx_stop),
        .rx_chip(rx_chip),
        .rx_chip_valid(rx_chip_valid),
        .match_threshold(match_threshold),

        .rx_symbol(rx_symbol),
        .rx_match_count(rx_match_count),
        .rx_correlation(rx_correlation),
        .rx_detect(rx_detect),
        .rx_symbol_valid(rx_symbol_valid)
    );

    // ------------------------------------------------
    // CLOCK GENERATION
    // 66.67 MHz clock, 15 ns period
    // ------------------------------------------------

    initial clk = 0;
    always #7.5 clk = ~clk;

    // ------------------------------------------------
    // VCD DUMP
    // ------------------------------------------------

    initial begin
        $dumpfile("dsss32_activity.vcd");
        $dumpvars(0, tb_dsss_32_controller);
    end

    // ------------------------------------------------
    // PN CODE REFERENCE
    // ------------------------------------------------

    function [31:0] pn_code;
        input [3:0] symbol;
        begin
            case(symbol)
                4'h0: pn_code = 32'hD9C3522E;
                4'h1: pn_code = 32'hED9C3522;
                4'h2: pn_code = 32'h2ED9C352;
                4'h3: pn_code = 32'h22ED9C35;
                4'h4: pn_code = 32'h522ED9C3;
                4'h5: pn_code = 32'h3522ED9C;
                4'h6: pn_code = 32'hC3522ED9;
                4'h7: pn_code = 32'h9C3522ED;
                4'h8: pn_code = 32'h8C96077B;
                4'h9: pn_code = 32'hB8C96077;
                4'hA: pn_code = 32'h7B8C9607;
                4'hB: pn_code = 32'h77B8C960;
                4'hC: pn_code = 32'h077B8C96;
                4'hD: pn_code = 32'h6077B8C9;
                4'hE: pn_code = 32'h96077B8C;
                4'hF: pn_code = 32'hC96077B8;
                default: pn_code = 32'hD9C3522E;
            endcase
        end
    endfunction

    // ------------------------------------------------
    // TASK 1: TRANSMITTER TEST
    // ------------------------------------------------

    task test_tx;
        input [3:0] symbol;
        integer k;
        reg [31:0] captured_code;
        reg held_chip;
        begin
            expected_code = pn_code(symbol);
            captured_code = 32'd0;

            @(negedge clk);
            if (tx_ready !== 1'b1)
                $fatal(1, "TX not ready for symbol %h", symbol);
            tx_symbol = symbol;
            tx_chip_ready = 1'b0;
            tx_start = 1'b1;

            @(negedge clk);
            tx_start = 1'b0;

            for (k = 31; k >= 0; k = k - 1) begin
                if (k == 31 || k == 16 || k == 0) begin
                    tx_chip_ready = 1'b0;
                    held_chip = tx_chip;
                    repeat (2) begin
                        @(posedge clk);
                        if (tx_chip_valid !== 1'b1 ||
                            tx_chip !== held_chip || tx_done !== 1'b0)
                            $fatal(1, "TX changed during stall at chip %0d", k);
                        @(negedge clk);
                    end
                end

                tx_chip_ready = 1'b1;
                @(posedge clk);
                if (tx_chip_valid !== 1'b1 || tx_done !== 1'b0 ||
                    tx_chip !== expected_code[k])
                    $fatal(1, "TX handshake or data mismatch at chip %0d", k);
                captured_code = {captured_code[30:0], tx_chip};
                @(negedge clk);
            end

            if (captured_code !== expected_code || tx_done !== 1'b1 ||
                tx_chip_valid !== 1'b0 || tx_ready !== 1'b1)
                $fatal(1, "TX completion mismatch for symbol %h", symbol);

            tx_chip_ready = 1'b0;
            @(negedge clk);
            if (tx_done !== 1'b0)
                $fatal(1, "TX done must be a one-cycle pulse");
            $display("TX PASS symbol %h", symbol);
        end
    endtask

    // ------------------------------------------------
    // TASK 2: RECEIVER TEST
    // ------------------------------------------------

    task test_rx;
        input [3:0] symbol;
        integer k;
        reg [31:0] code;

        begin
            code = pn_code(symbol);

            // Start RX
            @(negedge clk);
            rx_start = 1'b1;

            @(negedge clk);
            rx_start = 1'b0;

            // Allow registered start to be processed
            @(negedge clk);

            // Send 32 chips, MSB first
            for(k = 31; k >= 0; k = k - 1) begin

                @(negedge clk);
                rx_chip = code[k];
                rx_chip_valid = 1'b1;

                @(negedge clk);
                rx_chip_valid = 1'b0;

            end

            // Wait for decoding result
            wait(rx_symbol_valid == 1'b1);
            #1;

            $display("");
            $display("RX SYMBOL TEST = %h", symbol);
            $display("DECODED SYMBOL = %h", rx_symbol);
            $display("MATCH COUNT    = %d", rx_match_count);
            $display("CORRELATION    = %d", rx_correlation);
            $display("DETECTION      = %b", rx_detect);

            if((rx_symbol === symbol) &&
               (rx_match_count === 6'd32) &&
               (rx_correlation === 7'sd32) &&
               (rx_detect === 1'b1)) begin

                $display("RX PASS");

            end else begin

                $display("RX FAIL");
                errors = errors + 1;

            end

            // Leave a gap before next test
            @(negedge clk);
        end
    endtask

    // ------------------------------------------------
    // MAIN TEST SEQUENCE
    // ------------------------------------------------

    initial begin

        rst_n = 0;

        tx_start = 0;
        tx_symbol = 0;
        tx_chip_ready = 0;

        rx_start = 0;
        rx_stop = 0;
        rx_chip = 0;
        rx_chip_valid = 0;

        match_threshold = 6'd24;

        errors = 0;

        // Reset
        repeat(5) @(negedge clk);
        rst_n = 1;

        $display("");
        $display("================================");
        $display(" DSSS 32 CONTROLLER TEST START");
        $display("================================");

        // Test all 16 symbols
        for(symbol_num = 0;
            symbol_num < 16;
            symbol_num = symbol_num + 1) begin

            $display("");
            $display("================================");
            $display(" TESTING SYMBOL %h", symbol_num);
            $display("================================");

            // Transmitter test
            test_tx(symbol_num);

            // Receiver test
            test_rx(symbol_num);

        end

        // Final report
        $display("");
        $display("================================");
        $display("       FINAL TEST REPORT");
        $display("================================");

        if(errors == 0)
            $display("ALL TESTS PASSED");
        else
            $fatal(1, "TESTS FAILED = %0d", errors);

        $display("Total symbols tested = 16");

        $display("================================");

        #50;
        $finish;
    end

    // Simulation timeout
    initial begin
        #2000000;
        $fatal(1, "Simulation timeout");
    end

endmodule

// =============================================================================
// End of File   : dsss_32_controller_tb.v
// Authors       : Seema, Dr. Narendra C P, Chandra Mohan U
// Organization  : Bangalore Institute of Technology | In Collaboration with Banashree Semiconductors
// Copyright (c) 2026 Bangalore Institute of Technology & Banashree Semiconductors.
// All Rights Reserved.
// ===========================================================================

