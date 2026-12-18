module top #(
    parameter integer CLK_FREQ = 50000000,
    parameter integer BAUD = 115200
)(
    (* iopad_external_pin, clkbuf_inhibit *)
    input wire clk,

    (* iopad_external_pin *)
    input wire start_foil,

    (* iopad_external_pin *)
    input wire stop_foil,

    (* iopad_external_pin *)
    output wire uart_tx,

    (* iopad_external_pin *)
    output wire uart_tx_en,

    (* iopad_external_pin *)
    output wire clk_en
);

    assign clk_en = 1'b1;
    assign uart_tx_en = 1'b1;

    // ---------------------------------------
    // Synchronize foil inputs
    // ---------------------------------------

    reg start_meta = 1'b1;
    reg start_sync = 1'b1;
    reg stop_meta  = 1'b1;
    reg stop_sync  = 1'b1;

    reg start_prev = 1'b1;
    reg stop_prev  = 1'b1;

    always @(posedge clk) begin
        start_meta <= start_foil;
        start_sync <= start_meta;

        stop_meta <= stop_foil;
        stop_sync <= stop_meta;

        start_prev <= start_sync;
        stop_prev <= stop_sync;
    end

    wire start_event = start_prev && !start_sync;
    wire stop_event  = stop_prev && !stop_sync;

    // ---------------------------------------
    // Hardware timer
    // ---------------------------------------

    localparam integer TICKS_PER_US = CLK_FREQ / 1000000;
    localparam integer BIT_CYCLES = CLK_FREQ / BAUD;

    reg [31:0] timer_count = 0;
    reg [31:0] elapsed_us = 0;

    reg running = 0;
    reg armed = 1;

    reg packet_pending = 0;


    // ---------------------------------------
    // UART packet
    // ---------------------------------------

    reg [31:0] tx_value = 0;
    reg [2:0] byte_index = 0;
    reg [2:0] bit_index = 0;

    wire [7:0] checksum =
        8'hA5 ^
        tx_value[7:0] ^
        tx_value[15:8] ^
        tx_value[23:16] ^
        tx_value[31:24];

    reg [7:0] tx_byte;

    always @(*) begin
        case (byte_index)
            0: tx_byte = 8'hA5;
            1: tx_byte = tx_value[7:0];
            2: tx_byte = tx_value[15:8];
            3: tx_byte = tx_value[23:16];
            4: tx_byte = tx_value[31:24];
            5: tx_byte = checksum;
            default: tx_byte = 8'h00;
        endcase
    end

    // ---------------------------------------
    // UART transmitter 8-N-1
    // ---------------------------------------

    localparam [1:0] U_IDLE  = 2'd0;
    localparam [1:0] U_START = 2'd1;
    localparam [1:0] U_DATA  = 2'd2;
    localparam [1:0] U_STOP  = 2'd3;

    reg [1:0] uart_state = U_IDLE;

    reg [31:0] baud_count = 0;
    reg tx_reg = 1'b1;

    assign uart_tx = tx_reg;

    always @(posedge clk) begin

        if (armed && !running && start_event) begin
            // Count the first clock interval up to the next sampled edge.
            timer_count <= 1;
            running <= 1;
            armed <= 0;
        end

        else if (running && stop_event) begin
            elapsed_us <= timer_count / TICKS_PER_US;
            running <= 0;
            packet_pending <= 1;
        end

        else if (running) begin
            timer_count <= timer_count + 1'b1;
        end

        case (uart_state)

            U_IDLE: begin
                tx_reg <= 1'b1;
                baud_count <= 0;

                if (packet_pending) begin
                    tx_value <= elapsed_us;
                    packet_pending <= 0;

                    byte_index <= 0;
                    bit_index <= 0;

                    tx_reg <= 0;
                    uart_state <= U_START;
                end
            end

            U_START: begin
                if (baud_count >= BIT_CYCLES - 1) begin
                    baud_count <= 0;
                    bit_index <= 0;

                    tx_reg <= tx_byte[0];
                    uart_state <= U_DATA;
                end
                else begin
                    baud_count <= baud_count + 1'b1;
                end
            end

            U_DATA: begin
                if (baud_count >= BIT_CYCLES - 1) begin
                    baud_count <= 0;

                    if (bit_index == 7) begin
                        tx_reg <= 1'b1;
                        uart_state <= U_STOP;
                    end
                    else begin
                        bit_index <= bit_index + 1'b1;
                        tx_reg <= tx_byte[bit_index + 1'b1];
                    end
                end
                else begin
                    baud_count <= baud_count + 1'b1;
                end
            end

            U_STOP: begin
                if (baud_count >= BIT_CYCLES - 1) begin
                    baud_count <= 0;

                    if (byte_index == 5) begin
                        uart_state <= U_IDLE;
                        armed <= 1'b1;
                    end
                    else begin
                        byte_index <= byte_index + 1'b1;
                        tx_reg <= 0;
                        uart_state <= U_START;
                    end
                end
                else begin
                    baud_count <= baud_count + 1'b1;
                end
            end

            default: begin
                uart_state <= U_IDLE;
                tx_reg <= 1'b1;
                baud_count <= 0;
            end

        endcase
    end

endmodule
