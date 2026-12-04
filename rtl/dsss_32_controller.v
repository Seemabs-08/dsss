// =============================================================================
// dsss_32_controller.v
// Verilog-2001, synthesizable.
//
// TX requests and chip transfers use rising-edge ready/valid handshakes.
// RX inputs are registered before processing.
//
// Owner:            Seema B S
// Authors:          Seema, Dr. Narendra C P, Chandra Mohan U
// Organization:     Bangalore Institute of Technology
// Collaboration : In Collaboration with Banashree Semiconductors
// =============================================================================

`timescale 1ns/1ps

module dsss_32_controller (
    input  wire              clk,
    input  wire              rst_n,

    // Transmit symbol interface
    input  wire              tx_start,
    input  wire [3:0]        tx_symbol,
    output wire              tx_ready,
    output wire              tx_chip,
    output wire              tx_chip_valid,
    input  wire              tx_chip_ready,
    output reg               tx_done,

    // Receive chip interface
    input  wire              rx_start,
    input  wire              rx_stop,
    input  wire              rx_chip,
    input  wire              rx_chip_valid,
    input  wire [5:0]        match_threshold,
    output reg  [3:0]        rx_symbol,
    output reg  [5:0]        rx_match_count,
    output reg  signed [6:0] rx_correlation,
    output reg               rx_detect,
    output reg               rx_symbol_valid
);

    // -------------------------------------------------------------------------
    // INPUT REGISTERS
    // -------------------------------------------------------------------------


    reg        rx_start_reg;
    reg        rx_stop_reg;
    reg        rx_chip_reg;
    reg        rx_chip_valid_reg;
    reg [5:0]  match_threshold_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin

            rx_start_reg       <= 1'b0;
            rx_stop_reg        <= 1'b0;
            rx_chip_reg        <= 1'b0;
            rx_chip_valid_reg  <= 1'b0;
            match_threshold_reg <= 6'd0;
        end else begin

            rx_start_reg       <= rx_start;
            rx_stop_reg        <= rx_stop;
            rx_chip_reg        <= rx_chip;
            rx_chip_valid_reg  <= rx_chip_valid;
            match_threshold_reg <= match_threshold;
        end
    end

    // -------------------------------------------------------------------------
    // PN CODE MAPPING
    // -------------------------------------------------------------------------

    function [31:0] pn_code;
        input [3:0] symbol;
        begin
            case (symbol)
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

    function [5:0] popcount32;
        input [31:0] value;
        integer bit_i;
        begin
            popcount32 = 6'd0;
            for (bit_i = 0; bit_i < 32; bit_i = bit_i + 1)
                popcount32 = popcount32 + value[bit_i];
        end
    endfunction

    // -------------------------------------------------------------------------
    // TRANSMITTER
    // -------------------------------------------------------------------------

    reg [31:0] tx_shift;
    reg [5:0]  tx_chip_index;
    reg        tx_busy;

    assign tx_ready      = ~tx_busy;
    assign tx_chip_valid = tx_busy;
    assign tx_chip       = tx_shift[31];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_shift      <= 32'd0;
            tx_chip_index <= 6'd0;
            tx_busy       <= 1'b0;
            tx_done       <= 1'b0;
        end else begin
            tx_done <= 1'b0;

            if (!tx_busy) begin
                if (tx_start) begin
                    tx_shift      <= pn_code(tx_symbol);
                    tx_chip_index <= 6'd0;
                    tx_busy       <= 1'b1;
                end
            end else if (tx_chip_ready) begin
                tx_shift <= {tx_shift[30:0], 1'b0};

                if (tx_chip_index == 6'd31) begin
                    tx_busy <= 1'b0;
                    tx_done <= 1'b1;
                end else begin
                    tx_chip_index <= tx_chip_index + 6'd1;
                end
            end
        end
    end

    // -------------------------------------------------------------------------
    // RECEIVER
    // Pulse rx_start before the first chip. Stop or restart discards partial
    // words and pending results. Hold match_threshold through result delivery.
    // -------------------------------------------------------------------------

    reg        rx_active;
    reg [5:0]  rx_chip_index;
    reg [31:0] rx_shift;
    reg [31:0] rx_word;
    reg        rx_word_valid;

    reg [3:0] best_symbol_comb;
    reg [5:0] best_match_comb;
    reg [5:0] match_candidate;
    integer code_i;

    always @* begin
        best_symbol_comb = 4'd0;
        best_match_comb  = 6'd0;
        match_candidate  = 6'd0;

        for (code_i = 0; code_i < 16; code_i = code_i + 1) begin
            match_candidate =
                popcount32(~(rx_word ^ pn_code(code_i[3:0])));

            if (match_candidate > best_match_comb) begin
                best_match_comb  = match_candidate;
                best_symbol_comb = code_i[3:0];
            end
        end
    end

    wire signed [7:0] correlation_comb;

    assign correlation_comb =
        $signed({1'b0, best_match_comb, 1'b0}) - 8'sd32;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_active       <= 1'b0;
            rx_chip_index   <= 6'd0;
            rx_shift        <= 32'd0;
            rx_word         <= 32'd0;
            rx_word_valid   <= 1'b0;

            rx_symbol       <= 4'd0;
            rx_match_count  <= 6'd0;
            rx_correlation  <= 7'sd0;
            rx_detect       <= 1'b0;
            rx_symbol_valid <= 1'b0;

        end else if (rx_stop_reg || rx_start_reg) begin

            rx_active       <= rx_start_reg && !rx_stop_reg;
            rx_chip_index   <= 6'd0;
            rx_shift        <= 32'd0;
            rx_word_valid   <= 1'b0;
            rx_symbol_valid <= 1'b0;
            rx_detect       <= 1'b0;

        end else begin

            rx_symbol_valid <= rx_word_valid;
            rx_word_valid   <= 1'b0;

            if (rx_word_valid) begin
                rx_symbol      <= best_symbol_comb;
                rx_match_count <= best_match_comb;
                rx_correlation <= correlation_comb[6:0];
                rx_detect      <=
                    (best_match_comb >= match_threshold_reg);
            end

            if (rx_active && rx_chip_valid_reg) begin

                rx_shift <= {rx_shift[30:0], rx_chip_reg};

                if (rx_chip_index == 6'd31) begin
                    rx_chip_index <= 6'd0;
                    rx_word <= {rx_shift[30:0], rx_chip_reg};
                    rx_word_valid <= 1'b1;
                end else begin
                    rx_chip_index <= rx_chip_index + 6'd1;
                end
            end
        end
    end

endmodule

// =============================================================================
// End of File   : dsss_32_controller.v
// Authors       : Seema B S, Dr. Narendra C P, Chandra Mohan U
// Organization  : Bangalore Institute of Technology | In Collaboration with Banashree Semiconductors
// Copyright (c) 2026 Bangalore Institute of Technology & Banashree Semiconductors.
// All Rights Reserved.
// =============================================================================

