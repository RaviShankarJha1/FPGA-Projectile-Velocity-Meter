`timescale 1ns/1ps
module tb;
    reg clk = 0, start_foil = 1, stop_foil = 1;
    wire uart_tx, uart_tx_en, clk_en;
    top dut (.*);
    always #10 clk = ~clk;
    localparam BIT_NS = 8680;
    task check_byte(input [7:0] expected);
        integer i;
        reg [7:0] data;
        begin
            @(negedge uart_tx);
            #(BIT_NS/2);
            if (uart_tx !== 0) $fatal(1, "Bad start bit");
            for (i=0; i<8; i=i+1) begin
                #BIT_NS;
                data[i] = uart_tx;
            end
            #BIT_NS;
            if (uart_tx !== 1 || data !== expected)
                $fatal(1, "Expected %h, received %h", expected, data);
            $display("%02x", data);
        end
    endtask

    task measure(input integer cycles, input [31:0] us);
        begin
            @(negedge clk);
            start_foil = 0;
            repeat(cycles) @(negedge clk);
            stop_foil = 0;
            check_byte(8'ha5);
            check_byte(us[7:0]);
            check_byte(us[15:8]);
            check_byte(us[23:16]);
            check_byte(us[31:24]);
            check_byte(8'ha5 ^ us[7:0] ^ us[15:8] ^ us[23:16] ^ us[31:24]);
            start_foil = 1;
            stop_foil = 1;
            #20000;
        end
    endtask

    initial begin
        #200;
        measure(50000, 1000);
        measure(50, 1);
        measure(49, 0);
        $display("PASS");
        $finish;
    end
    initial #5000000 $fatal(1, "Simulation timeout");
endmodule
