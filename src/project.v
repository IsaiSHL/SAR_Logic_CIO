/*
 * Copyright (c) 2024 Your Name
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_sar_logic (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

    // Mapeo de pines dedicados de entrada (ui_in)
    wire start_conversion = ui_in[0]; // Pulso o nivel alto para iniciar conversión
    wire comparator_out   = ui_in[1]; // Salida digital del comparador analógico (0 o 1)

    // Registros internos de la máquina de estados SAR
    reg [7:0] sar_reg;     // Bits ya decididos
    reg [7:0] mask;        // Máscara del bit actual en prueba
    reg [2:0] bit_index;   // Índice del bit actual (7 down to 0)
    reg       converting;  // 1 = convirtiendo, 0 = en espera / terminado

    // Lógica secuencial del SAR (reset activo en bajo: !rst_n)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sar_reg    <= 8'b0000_0000;
            mask       <= 8'b0000_0000;
            bit_index  <= 3'd0;
            converting <= 1'b0;
        end else begin
            if (!converting && start_conversion) begin
                // Inicio de conversión: prepara prueba del MSB (bit 7)
                converting <= 1'b1;
                sar_reg    <= 8'b0000_0000;
                mask       <= 8'b1000_0000;
                bit_index  <= 3'd7;
            end else if (converting) begin
                // Si Vin > Vdac (comparator_out == 1), conserva el bit probado en 1
                if (comparator_out) begin
                    sar_reg <= sar_reg | mask;
                end

                // Avanza al siguiente bit hacia la derecha
                mask      <= (mask >> 1);
                bit_index <= bit_index - 3'd1;

                // Si acabamos de evaluar el LSB (bit 0), termina la conversión
                if (bit_index == 3'd0) begin
                    converting <= 1'b0;
                end
            end
        end
    end

    // Salidas dedicadas (uo_out[7:0]):
    // Durante la conversión envía (sar_reg | mask) para que el DAC externo evalúe el bit de prueba.
    // Al terminar (converting == 0), mask es 0, por lo que mantiene el resultado digital final.
    assign uo_out = sar_reg | mask;

    // Pines bidireccionales (uio):
    // Configuramos uio[0] como salida para la bandera conversion_done (EOC) y el resto como entradas (0)
    assign uio_oe  = 8'b0000_0001;
    assign uio_out = {7'b000_0000, ~converting}; // uio_out[0] = 1 cuando termina

    // Lista de entradas no utilizadas para evitar advertencias del sintetizador (Verilator / Yosys)
    wire _unused = &{ena, ui_in[7:2], uio_in, 1'b0};

endmodule
