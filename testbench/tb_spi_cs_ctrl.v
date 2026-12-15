`timescale 1ns / 1ps

module tb_spi_cs_ctrl;

    reg sys_clk;
    reg sys_rst_n;
    reg assert_cs;
    reg deassert_cs;

    wire cs_n;

    spi_cs_ctrl dut (
        .sys_clk(sys_clk),
        .sys_rst_n(sys_rst_n),
        .assert_cs(assert_cs),
        .deassert_cs(deassert_cs),
        .cs_n(cs_n)
    );

    always #5 sys_clk = ~sys_clk;

    initial begin
        sys_clk = 1'b0;
        sys_rst_n = 1'b0;
        assert_cs = 1'b0;
        deassert_cs = 1'b0;

        repeat (5) @(posedge sys_clk);
        sys_rst_n = 1'b1;

        @(negedge sys_clk);
        assert_cs = 1'b1;

        @(posedge sys_clk);
        #1 assert_cs = 1'b0;

        #50;

        @(negedge sys_clk);
        deassert_cs = 1'b1;

        @(posedge sys_clk);
        #1 deassert_cs = 1'b0;

        #30;

        $display("tb_spi_cs_ctrl complete");
        $finish;
    end

endmodule