`timescale 1ns / 1ps

module conv11_mul_E2 #(
    parameter INT       = 8,
    parameter MUL_DELAY = 4  // 1拍外部寄存 + 3拍DSP内部流水 = 4拍
)
(
    input  wire                 clk,
    input  wire [INT-1 : 0]     a,    // 有符号
    input  wire [INT-1 : 0]     b,    // 有符号
    input  wire [INT-1 : 0]     c,    // 无符号，非对称量化图片数据
    output wire [INT*2-1 : 0]   a_c,  // 16-bit 输出
    output wire [INT*2-1 : 0]   b_c   // 16-bit 输出
);


    // =========================================================================
    // 1. 组合逻辑：位宽扩展与 SIMD 拼位 (不占用时钟拍数)
    // 信号通过 assign 直接连到 APM 输入端口，消除了外部 Slice 寄存器对布线的压力
    // =========================================================================
    wire signed [11:0] a_ext = {{4{a[INT-1]}}, a}; // 符号位扩展 [cite: 857]
    wire signed [11:0] b_ext = {{4{b[INT-1]}}, b}; 
    wire signed [8:0]  c_ext = {1'b0, c};          // 无符号补 0 扩展 [cite: 56]

    // X 端口接 a 和 b，Y 端口接 c (广播模式)
    wire [29:0] x_in = {6'b000_000, a_ext, b_ext};
    wire [17:0] y_in = {c_ext, c_ext};

    // =========================================================================
    // 2. GTP_APM_E2 原语实例化 (4 拍全流水线配置)
    // 延迟核算：(X/Y_REG=2) + (MULT_REG=1) + (P_REG=1) = 4 拍 [cite: 307]
    // =========================================================================
    wire [47:0] p_out;

    GTP_APM_E2 #(
        .GRS_EN         ("TRUE"),
        .ASYNC_RST      (0),      // 选择同步复位 [cite: 314]
        
        // --- 核心配置：将 4 拍流水线压入硬核内部 ---
        .X_REG          (2),      // 使用 XREG1 + XREG2 (消耗 2 拍) [cite: 307]
        .XB_REG         (0),
        .Y_REG          (2),      // 使用 YREG1 + YREG2 (消耗 2 拍) [cite: 307]
        .Z_REG          (0),
        .MULT_REG       (1),      // 乘法器流水线寄存器 (消耗 1 拍) [cite: 307]
        .P_REG          (1),      // 输出寄存器 (消耗 1 拍) [cite: 307]
        
        .USE_SIMD       (1),      // 开启 SIMD 模式实现双路乘法 [cite: 17, 233]
        .USE_MULT       (1),      // 开启乘法器单元 [cite: 307]
        .USE_POSTADD    (0),      // 关闭后级累加器以降低功耗
        .X_SEL          (0),      // 选择 X 端口输入而非级联输入 [cite: 314]
        .XB_SEL         (0)
    ) u_apm_4cycle (
        .P              (p_out),
        .CLK            (clk),

        // 数据输入：由外部 assign 逻辑直接送入
        .X              (x_in), 
        .Y              (y_in), 
        
        // --- 时钟使能信号：必须开启 X2/Y2 才能实现 2 拍输入延迟 ---
        .CEX1           (1'b1),
        .CEX2           (1'b1),   // 开启 XREG2 对应 X_REG=2 [cite: 299]
        .CEY1           (1'b1),
        .CEY2           (1'b1),   // 开启 YREG2 对应 Y_REG=2 [cite: 299]
        .CEM            (1'b1),   // 开启 MULT_REG 使能 [cite: 299]
        .CEP            (1'b1),   // 开启 P_REG 使能 [cite: 299]

        // 模式控制：MODEIN[0]=0 以支持 X_REG=2, MODEIN[4]=0 以支持 Y_REG=2 [cite: 307, 323]
        .MODEIN         (5'b00110), 
        .MODEY          (3'b000), 
        .MODEZ          (4'b0000),

        // 其余端口保持静默
        .XB(25'd0), .Z(48'd0), .CPI(48'd0), .CIN(1'b0),
        .RSTX(1'b0), .RSTY(1'b0), .RSTM(1'b0), .RSTP(1'b0)
    );

    // =========================================================================
    // 3. 输出数据提取 (SIMD 模式)
    // SIMD 12x9 下，P[47:24] 为高通道结果，P[23:0] 为低通道结果 [cite: 233]
    // =========================================================================
    assign a_c = p_out[39:24]; // 提取高通道 16-bit
    assign b_c = p_out[15:0];  // 提取低通道 16-bit

endmodule