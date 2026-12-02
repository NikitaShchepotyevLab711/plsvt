// Гребенчатый БИХ-фильтр для подавления сетевой помехи 50 Гц
//---------------------------------------------------------------------------------------------
// 0 дБ   0───────\       /──100──\       /──────200 Гц
//                 \     /         \     /
// −∞ дБ             ▼50             ▼150
//---------------------------------------------------------------------------------------------
// модуль принимает значение АЦП по sample_in, защелкивает его по input_valid в current_sample
// принятые в current_sample значения суммируются с задержанными на 32 отчета значениями
//---------------------------------------------------------------------------------------------------
// формула фильтра: y[n] = 0.925*(x[n]+x[n-32])-0.85*y[n-32]
// в 16битном масштабе, *32767, формула: T  = 30310*(x[n]+x[n-32])-27852*y[n-32], где Т ~ y[n]*32767
//---------------------------------------------------------------------------------------------------
// значения АЦП накапливаются в памяти mem, где биты 0-19 - выходные значения фильтра y, 20-35 - входные x
// y_next - значение y[n] из уравнения, использующееся задержанным на 32 отсчетадля обратной связи (20бит) 
// и выдачи как результата (16бит)
// x_ и y_product это 30310*(x[n]+x[n-32]) и 27852*y[n-32] соотв-но. То есть умноженные на коэф-ты сумма и обр.связь
// accumulator - значение T из уравнения
// rounding - accumulator + 16383 или 16384 (в зависимости от знака), чтобы округление в младшую сторону всегда было верным
// далее получаем y_next (у[n]), отбрасывая 16 битов от rounding (деля Т на 32767)
// выдаем y_next наружу как sample_out и накапливаем в памяти для обратной связи

module adc_iir_comb #(
    parameter signed [15:0] K_Q15 = 16'sd30310,
    parameter signed [15:0] RHO_Q15 = 16'sd27852
) (
    input  wire               clk,
    input  wire               rst_n,
    input  wire signed [15:0] sample_in,
    input  wire               input_valid,
    output reg  signed [15:0] sample_out,
    output reg                output_valid
);

// Гребёнка на 50, 150, 250 Гц и далее при 3200 отсчётах/с.
// y[n] = (K_Q15*(x[n] + x[n-32]) - RHO_Q15*y[n-32]) / 32768.
// Для постоянного уровня у этой пары 2*K_Q15 - RHO_Q15 = 32768.

reg [35:0] mem [0:31];
reg [4:0] next_slot; // указатель чтения из памяти
reg [5:0] samples_seen;

reg [35:0] past_pair;
reg signed [15:0] current_sample;
reg [4:0] current_slot; // указатель записи в память
reg past_exists;
reg pending;
wire signed [19:0] y_next;

// Кольцевой буфер продвигается только по input_valid. Читаем старую пару x и y,
// на следующем такте заменяем её текущими входом и выходом
always @(posedge clk) begin
    if (input_valid)
        past_pair <= mem[next_slot];
    if (rst_n && pending)
        mem[current_slot] <= {current_sample, y_next};
end

wire signed [15:0] x_past = past_exists ? past_pair[35:20] : 16'sd0;
wire signed [19:0] y_past = past_exists ? past_pair[19:0] : 20'sd0;
wire signed [16:0] x_sum =
    $signed({current_sample[15], current_sample}) + $signed({x_past[15], x_past});
wire signed [32:0] x_product = x_sum * K_Q15;
wire signed [35:0] y_product = y_past * RHO_Q15;
wire signed [36:0] accumulator =
    $signed({{4{x_product[32]}}, x_product}) - $signed({y_product[35], y_product});

// Округление
wire signed [36:0] rounding = accumulator +
    (accumulator[36] ? 37'sd16383 : 37'sd16384);
// Деление на 32767
assign y_next = rounding[34:15];

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        next_slot      <= 5'd0;
        samples_seen   <= 6'd0;
        current_sample <= 16'sd0;
        current_slot   <= 5'd0;
        past_exists    <= 1'b0;
        pending        <= 1'b0;
        sample_out     <= 16'sd0;
        output_valid   <= 1'b0;
    end else begin
        pending      <= input_valid;
        output_valid <= pending;
        if (input_valid) begin
            current_sample <= sample_in;
            current_slot   <= next_slot;
            next_slot      <= next_slot + 5'd1;
            past_exists    <= (samples_seen == 6'd32); // подтверждаем что 32-ой отсчет для обратной связи накоплен
            if (samples_seen < 6'd32)
                samples_seen <= samples_seen + 6'd1;
        end

        // наружу выдаем только 16 бит, превышающие значения и в сторону +, и -, ограничиваются
        if (pending) begin
            if (y_next > 20'sd32767)
                sample_out <= 16'sh7fff;
            else if (y_next < -20'sd32768)
                sample_out <= 16'sh8000;
            else
                sample_out <= y_next[15:0];
        end
    end
end

endmodule
