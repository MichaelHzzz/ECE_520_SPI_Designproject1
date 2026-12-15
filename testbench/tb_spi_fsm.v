`timescale 1ns / 1ps

module tb_spi_fsm;

    reg sys_clk;
    reg sys_rst_n;
    reg spi_en;
    reg start;
    reg fall_en;
    reg rise_en;

    wire sclk;
    wire clk_div_en;
    wire load;
    wire latch_rx;
    wire assert_cs;
    wire deassert_cs;
    wire busy;
    wire done;

    integer i;
    integer timeout_count;

    spi_fsm dut (
        .sys_clk(sys_clk),
        .sys_rst_n(sys_rst_n),
        .spi_en(spi_en),
        .start(start),
        .fall_en(fall_en),
        .rise_en(rise_en),
        .sclk(sclk),
        .clk_div_en(clk_div_en),
        .load(load),
        .latch_rx(latch_rx),
        .assert_cs(assert_cs),
        .deassert_cs(deassert_cs),
        .busy(busy),
        .done(done)
    );

    always #5 sys_clk = ~sys_clk;

    initial begin
        sys_clk   = 1'b0;
        sys_rst_n = 1'b0;
        spi_en    = 1'b0;
        start     = 1'b0;
        fall_en   = 1'b0;
        rise_en   = 1'b0;

        // Hold reset for 5 clock cycles
        repeat (5) @(posedge sys_clk);

        // Release reset and enable the controller
        @(negedge sys_clk);
        sys_rst_n = 1'b1;
        spi_en    = 1'b1;

        @(posedge sys_clk);
        #1;
        if (sclk !== 1'b1 || busy !== 1'b0 || done !== 1'b0)
            $fatal(1, "FAIL: incorrect reset or idle outputs");

        // Start the first transfer
        @(negedge sys_clk);
        start = 1'b1;

        @(posedge sys_clk);
        #1;
        start = 1'b0;

        if (busy !== 1'b1)
            $fatal(1, "FAIL: busy did not assert after start");

        // Send another start pulse while the first transfer is busy
        @(negedge sys_clk);
        start = 1'b1;

        @(posedge sys_clk);
        #1;
        start = 1'b0;

        if (busy !== 1'b1)
            $fatal(1, "FAIL: first transfer did not remain busy");

        // Provide 16 falling-edge and rising-edge enable pairs
        for (i = 0; i < 16; i = i + 1) begin
            @(negedge sys_clk);
            fall_en = 1'b1;

            @(posedge sys_clk);
            #1;
            fall_en = 1'b0;

            @(negedge sys_clk);
            rise_en = 1'b1;

            @(posedge sys_clk);
            #1;
            rise_en = 1'b0;
        end

        // Wait up to 5 clock cycles for the completion pulse
        timeout_count = 0;
        while ((done !== 1'b1) && (timeout_count < 5)) begin
            @(posedge sys_clk);
            #1;
            timeout_count = timeout_count + 1;
        end

        if (done !== 1'b1)
            $fatal(1, "FAIL: done did not assert after 16 rising edges");

        if (latch_rx !== 1'b1 || deassert_cs !== 1'b1)
            $fatal(1, "FAIL: latch_rx or deassert_cs did not assert at completion");

        // The completion signals should clear after one cycle
        @(posedge sys_clk);
        #1;
        if (done !== 1'b0 || latch_rx !== 1'b0 || deassert_cs !== 1'b0)
            $fatal(1, "FAIL: completion signals did not clear after one cycle");

        // Check that the FSM returns to idle and does not start a second transfer
        repeat (3) begin
            @(posedge sys_clk);
            #1;

            if (busy !== 1'b0)
                $fatal(1, "FAIL: busy remained high after completion");

            if (assert_cs !== 1'b0 || load !== 1'b0)
                $fatal(1, "FAIL: a second transfer started");
        end

        $display("PASS: start request during busy was ignored");
        $display("PASS: one transfer completed and no second transfer started");
        $display("tb_spi_fsm complete");

        $finish;
    end

endmodule