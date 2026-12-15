`timescale 1ns / 1ps

module tb_spi_master;

    reg sys_clk;
    reg sys_rst_n;
    reg spi_en;
    reg [7:0] clk_div;
    reg start;
    reg [15:0] tx_data;
    reg miso;

    wire cs_n;
    wire sclk;
    wire mosi;
    wire [15:0] rx_data;
    wire busy;
    wire done;

    reg [15:0] miso_frame;
    reg [15:0] tx_frame;
    integer bit_index;
    integer tx_bit_index;
    integer wait_cycles;
    reg check_mosi;

    spi_master dut (
        .sys_clk(sys_clk),
        .sys_rst_n(sys_rst_n),
        .spi_en(spi_en),
        .clk_div(clk_div),
        .start(start),
        .tx_data(tx_data),
        .miso(miso),
        .cs_n(cs_n),
        .sclk(sclk),
        .mosi(mosi),
        .rx_data(rx_data),
        .busy(busy),
        .done(done)
    );

    // 50 MHz system clock
    always #5 sys_clk = ~sys_clk;

    // SPI Mode 3 peripheral model:
    // Change MISO on falling SCLK edges.
    always @(negedge sclk) begin
        if ((cs_n === 1'b0) && (bit_index < 16)) begin
            miso = miso_frame[15-bit_index];
            bit_index = bit_index + 1;
        end
    end

    // Check that MOSI sends the transmit frame MSB first.
    always @(posedge sclk) begin
        if (check_mosi && (tx_bit_index < 16)) begin
            if (mosi !== tx_frame[15-tx_bit_index])
                $fatal(1, "FAIL: MOSI bit %0d was incorrect",
                       tx_bit_index);

            // CS must remain asserted through the final rising SCLK edge.
            if ((tx_bit_index == 15) && (cs_n !== 1'b0))
                $fatal(1, "FAIL: CS deasserted before the final rising edge");

            tx_bit_index = tx_bit_index + 1;
        end
    end

    // Set up and start one transfer.
    task start_transfer;
        input [15:0] transmit_frame;
        input [15:0] receive_frame;
        begin
            tx_data = transmit_frame;
            tx_frame = transmit_frame;
            miso_frame = receive_frame;
            bit_index = 0;
            tx_bit_index = 0;
            miso = 1'b0;
            check_mosi = 1'b1;

            @(negedge sys_clk);
            start = 1'b1;

            @(negedge sys_clk);
            start = 1'b0;

            // CS should assert before the first falling SCLK edge.
            wait (cs_n === 1'b0);

            if (bit_index != 0)
                $fatal(1, "FAIL: SCLK started before CS was asserted");

            if (busy !== 1'b1)
                $fatal(1, "FAIL: busy did not assert for the transfer");
        end
    endtask

    // Wait for completion and check the received data and idle state.
    task check_transfer_complete;
        input [15:0] expected_receive_frame;
        begin
            wait_cycles = 0;

            // Allow up to 200 system-clock cycles for done.
            while ((done !== 1'b1) && (wait_cycles < 200)) begin
                @(posedge sys_clk);
                #1;
                wait_cycles = wait_cycles + 1;
            end

            if (done !== 1'b1)
                $fatal(1, "FAIL: transfer did not assert done");

            // Allow the shift register to capture rx_data on the next clock.
            @(posedge sys_clk);
            #1;

            if (rx_data !== expected_receive_frame)
                $fatal(1, "FAIL: expected rx_data %h, received %h",
                       expected_receive_frame, rx_data);

            if (bit_index != 16)
                $fatal(1, "FAIL: expected 16 MISO bits, received %0d",
                       bit_index);

            if (tx_bit_index != 16)
                $fatal(1, "FAIL: expected 16 MOSI bits, sent %0d",
                       tx_bit_index);

            if (done !== 1'b0)
                $fatal(1, "FAIL: done did not clear after one cycle");

            check_mosi = 1'b0;

            // Confirm five idle clock cycles before another transfer.
            repeat (5) begin
                @(posedge sys_clk);
                #1;

                if (busy !== 1'b0 || cs_n !== 1'b1 || sclk !== 1'b1)
                    $fatal(1, "FAIL: SPI outputs were not idle between transfers");
            end
        end
    endtask

    initial begin
        sys_clk    = 1'b0;
        sys_rst_n  = 1'b0;
        spi_en     = 1'b0;
        clk_div    = 8'd2;
        start      = 1'b0;
        tx_data    = 16'hA5C3;
        miso       = 1'b0;

        miso_frame  = 16'h1940;
        tx_frame    = 16'hA5C3;
        bit_index   = 0;
        tx_bit_index = 0;
        wait_cycles = 0;
        check_mosi  = 1'b0;

        // Hold reset for five clock cycles.
        repeat (5) begin
            @(posedge sys_clk);
            #1;

            if (cs_n !== 1'b1 || sclk !== 1'b1 ||
                busy !== 1'b0 || mosi !== 1'b0)
                $fatal(1, "FAIL: incorrect reset outputs");
        end

        // Release reset and enable the SPI master.
        @(negedge sys_clk);
        sys_rst_n = 1'b1;
        spi_en    = 1'b1;

        @(posedge sys_clk);
        #1;

        if (cs_n !== 1'b1 || sclk !== 1'b1 || busy !== 1'b0)
            $fatal(1, "FAIL: incorrect idle outputs after reset");

        // Test 1: transfer with an extra start request while busy.
        $display("Test 1: transfer with start request while busy");
        start_transfer(16'hA5C3, 16'h1940);

        // Wait until at least two MISO bits have started.
        wait (bit_index >= 2);

        if (busy !== 1'b1)
            $fatal(1, "FAIL: transfer was not busy for the second start");

        // Send a second start pulse while the transfer is active.
        @(negedge sys_clk);
        start = 1'b1;

        @(negedge sys_clk);
        start = 1'b0;

        check_transfer_complete(16'h1940);
        $display("PASS: start request while busy was ignored");

        // Test 2: first transfer in the back-to-back pair.
        $display("Test 2: first back-to-back transfer");
        start_transfer(16'hA5C3, 16'h1940);
        check_transfer_complete(16'h1940);

        // Test 3: second transfer; the previous task checked five idle cycles.
        $display("Test 3: second back-to-back transfer");
        start_transfer(16'hA5C3, 16'h1940);
        check_transfer_complete(16'h1940);
        $display("PASS: back-to-back transfers had the required idle gap");

        // Test 4: start must be ignored while spi_en is low.
        $display("Test 4: start while spi_en is low");

        @(negedge sys_clk);
        spi_en = 1'b0;

        @(negedge sys_clk);
        start = 1'b1;

        @(negedge sys_clk);
        start = 1'b0;

        repeat (5) begin
            @(posedge sys_clk);
            #1;

            if (busy !== 1'b0 || cs_n !== 1'b1 ||
                sclk !== 1'b1 || done !== 1'b0)
                $fatal(1, "FAIL: transfer started while spi_en was low");
        end

        $display("PASS: start was ignored while spi_en was low");
        $display("====================================");
        $display("SPI MASTER TEST COMPLETE");
        $display("All integrated tests passed");
        $display("====================================");

        $finish;
    end

endmodule