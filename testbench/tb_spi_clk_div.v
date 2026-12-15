`timescale 1ns / 1ps

module tb_spi_clk_div;

    reg sys_clk;
    reg sys_rst_n;
    reg [7:0] clk_div;
    reg en;

    wire fall_en;
    wire rise_en;

    integer cycle_idx;
    integer pulse_idx;
    integer zero_cycle;

    spi_clk_div dut (
        .sys_clk(sys_clk),
        .sys_rst_n(sys_rst_n),
        .clk_div(clk_div),
        .en(en),
        .fall_en(fall_en),
        .rise_en(rise_en)
    );

    always #5 sys_clk = ~sys_clk;

    initial begin
        sys_clk  = 1'b0;
        sys_rst_n = 1'b0;
        clk_div  = 8'd2;
        en       = 1'b0;

        // Check reset for 5 clock cycles
        repeat (5) begin
            @(posedge sys_clk);
            #1;
            if (fall_en !== 1'b0 || rise_en !== 1'b0)
                $fatal(1, "FAIL: outputs should be low during reset");
        end

        // Release reset while the divider is disabled
        @(negedge sys_clk);
        sys_rst_n = 1'b1;

        @(posedge sys_clk);
        #1;
        if (fall_en !== 1'b0 || rise_en !== 1'b0)
            $fatal(1, "FAIL: outputs should remain low while en is 0");

        // Test clk_div = 2
        @(negedge sys_clk);
        clk_div = 8'd2;
        en = 1'b1;
        pulse_idx = 0;

        // With clk_div = 2, pulses should be 3 clock cycles apart.
        // The first pulse should be fall_en.
        for (cycle_idx = 0; cycle_idx < 24; cycle_idx = cycle_idx + 1) begin
            @(posedge sys_clk);
            #1;

            if (cycle_idx < 2 || ((cycle_idx - 2) % 3 != 0)) begin
                if (fall_en !== 1'b0 || rise_en !== 1'b0)
                    $fatal(1, "FAIL: unexpected pulse during clk_div = 2 test");
            end else begin
                if ((pulse_idx % 2) == 0) begin
                    if (fall_en !== 1'b1 || rise_en !== 1'b0)
                        $fatal(1, "FAIL: expected fall_en pulse");
                end else begin
                    if (fall_en !== 1'b0 || rise_en !== 1'b1)
                        $fatal(1, "FAIL: expected rise_en pulse");
                end
                pulse_idx = pulse_idx + 1;
            end
        end

        if (pulse_idx != 8)
            $fatal(1, "FAIL: expected 8 alternating pulses for clk_div = 2");

        $display("PASS: clk_div = 2 pulses alternate every 3 clock cycles");

        // Disable the divider and check that pulses stop
        @(negedge sys_clk);
        en = 1'b0;

        repeat (3) begin
            @(posedge sys_clk);
            #1;
            if (fall_en !== 1'b0 || rise_en !== 1'b0)
                $fatal(1, "FAIL: pulses should stop when en is 0");
        end

        $display("PASS: pulses stop when en is deasserted");

        // Test clk_div = 0: pulses should alternate every clock cycle
        @(negedge sys_clk);
        clk_div = 8'd0;
        en = 1'b1;

        for (zero_cycle = 0; zero_cycle < 8; zero_cycle = zero_cycle + 1) begin
            @(posedge sys_clk);
            #1;

            if ((zero_cycle % 2) == 0) begin
                if (fall_en !== 1'b1 || rise_en !== 1'b0)
                    $fatal(1, "FAIL: expected fall_en for clk_div = 0");
            end else begin
                if (fall_en !== 1'b0 || rise_en !== 1'b1)
                    $fatal(1, "FAIL: expected rise_en for clk_div = 0");
            end
        end

        $display("PASS: clk_div = 0 pulses alternate every clock cycle");

        // Disable again and confirm both outputs return low
        @(negedge sys_clk);
        en = 1'b0;

        @(posedge sys_clk);
        #1;
        if (fall_en !== 1'b0 || rise_en !== 1'b0)
            $fatal(1, "FAIL: outputs should be low after disabling");

        $display("PASS: tb_spi_clk_div complete");
        $finish;
    end

endmodule