`timescale 1ns / 1ps

module tb_spi_shift_reg;

    reg sys_clk;
    reg sys_rst_n;
    reg fall_en;
    reg rise_en;
    reg load;
    reg [15:0] tx_data;
    reg miso;
    reg latch_rx;

    wire mosi;
    wire [15:0] rx_data;

    integer i;

    spi_shift_reg dut (
        .sys_clk(sys_clk),
        .sys_rst_n(sys_rst_n),
        .fall_en(fall_en),
        .rise_en(rise_en),
        .load(load),
        .tx_data(tx_data),
        .miso(miso),
        .latch_rx(latch_rx),
        .mosi(mosi),
        .rx_data(rx_data)
    );

    always #5 sys_clk = ~sys_clk;

    initial begin
        sys_clk   = 1'b0;
        sys_rst_n = 1'b0;
        fall_en   = 1'b0;
        rise_en   = 1'b0;
        load      = 1'b0;
        tx_data   = 16'hA5C3;
        miso      = 1'b0;
        latch_rx  = 1'b0;

        // Hold reset for 5 clock cycles and check reset outputs
        repeat (5) begin
            @(posedge sys_clk);
            #1;
            if (mosi !== 1'b0 || rx_data !== 16'h0000)
                $fatal(1, "FAIL: incorrect reset outputs");
        end

        // Change controls away from the active clock edge
        @(negedge sys_clk);
        sys_rst_n = 1'b1;

        // Load the transmit word
        @(negedge sys_clk);
        load = 1'b1;

        @(posedge sys_clk);
        #1;
        load = 1'b0;

        // Send 16 bits, MSB first, while receiving FF00
        for (i = 0; i < 16; i = i + 1) begin
            // Falling edge: update the MOSI bit
            @(negedge sys_clk);
            fall_en = 1'b1;

            @(posedge sys_clk);
            #1;
            fall_en = 1'b0;

            // Rising edge: sample MOSI and shift in MISO
            @(negedge sys_clk);
            if (i < 8)
                miso = 1'b1;
            else
                miso = 1'b0;

            rise_en = 1'b1;

            @(posedge sys_clk);
            #1;
            rise_en = 1'b0;

            if (mosi !== tx_data[15-i])
                $fatal(1, "FAIL: MOSI bit %0d was incorrect", i);
        end

        // Capture the received word
        @(negedge sys_clk);
        latch_rx = 1'b1;

        @(posedge sys_clk);
        #1;
        latch_rx = 1'b0;

        if (rx_data !== 16'hFF00)
            $fatal(1, "FAIL: expected rx_data = FF00, got %h", rx_data);

        $display("PASS: MOSI transmitted A5C3 MSB first");
        $display("PASS: rx_data = FF00");
        $display("tb_spi_shift_reg complete");

        $finish;
    end

endmodule