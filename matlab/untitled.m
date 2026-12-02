fs = 3200; % отсчетов в секунду
f_noise = 49.5;   % частота наводки, Гц

wideNotch = designfilt('bandstopiir', ...
    'PassbandFrequency1', 45, ...
    'StopbandFrequency1', 48, ...
    'StopbandFrequency2', 52, ...
    'PassbandFrequency2', 55, ...
    'PassbandRipple1', 0.5, ...
    'StopbandAttenuation', 90, ...
    'PassbandRipple2', 0.5, ...
    'DesignMethod', 'ellip', ...
    'SampleRate', fs);

wideNotch150 = designfilt('bandstopiir', ...
    'PassbandFrequency1', 140, ...
    'StopbandFrequency1', 147, ...
    'StopbandFrequency2', 153, ...
    'PassbandFrequency2', 160, ...
    'PassbandRipple1', 0.5, ...
    'StopbandAttenuation', 30, ...
    'PassbandRipple2', 0.5, ...
    'DesignMethod', 'ellip', ...
    'SampleRate', fs);

% чтение файла из ПО (скачок)
data = readtable('C:\Users\Admin-PC\Desktop\sny\plsvt\DevTelemetry.csv');
disp(data(1:5, {'Id', 'TimeStamp', 'Value0'})) % фиксируем первые 5 значений

% чтение файла из ПО (скачок)
data_volt = readtable('C:\Users\Admin-PC\Desktop\sny\plsvt\DevTelemetry_volt.csv');
disp(data_volt(1:5, {'Id', 'TimeStamp', 'Value0'})) % фиксируем первые 5 значений

adc = double(data.Value0(:)); % Берем столбец Value0 из таблицы, (:) делает из него точно столбец чисел
t_csv = (0:numel(adc)-1)'/fs;

adc_volt = double(data_volt.Value0(:)); % Берем столбец Value0 из таблицы, (:) делает из него точно столбец чисел
t_csv_volt = (0:numel(adc_volt)-1)'/fs;

[Hwide, fwide] = freqz(wideNotch, 65536, fs);

figure
plot(fwide, 20*log10(max(abs(Hwide), 1e-12)))
xlim([40 60])
ylim([-100 2])
grid on
xlabel('Частота, Гц')
ylabel('Усиление, дБ')
title('АЧХ')

format long g
B = wideNotch.Numerator;
A = wideNotch.Denominator;

disp('Порядок фильтра:')
disp(filtord(wideNotch))

disp('Число секций:')
disp(size(B, 1))

disp('Коэффициенты B:')
disp(B)

disp('Коэффициенты A:')
disp(A)

% t = (0:2*fs-1)'/fs; % расчеты от 0 до 6400, деленные на частоту = время
% useful = 0.3 + 0.15*sin(2*pi*2*t); % форма полезного сигнала
% raw = useful + 0.03*sin(2*pi*f_noise*t); % добавка помехи к полезному сигналу
% filtered = filter(wideNotch, raw); % отфильтрованный сигнал
% 
% figure
% plot(t, raw, t, filtered,'LineWidth', 1)
% xlim([0.5 1])
% grid on
% xlabel('Время, с')
% ylabel('Сигнал')
% legend('С наводкой', 'После фильтра')

% figure
% zplane(B, A)
% grid on
% 
% figure
% impz(B, A, 3200, fs)
% grid on

dcgain = prod(sum(B, 2) ./ sum(A, 2)); % вычисляем изменение сигнала y/x (у выход, х вход) как частно сумм коэффов. prod = переменожение
dcgain150hz = prod(sum(wideNotch150.Numerator, 2) ./ sum(wideNotch150.Denominator, 2)); 

% реакция на быстрые изменения сигнала
t2 = (0:30*fs-1)'/fs;
useful2 = 0.3 + 0.15*sin(2*pi*2*t2); % форма полезного сигнала
raw2 = useful2 + 0.03*sin(2*pi*f_noise*t2); % добавка помехи к полезному сигналу
filtered2 = filter(wideNotch, raw2)/dcgain; % отфильтрованный сигнал

precount = 5*fs; % условные 16000 отсчетов до начала скачка в АЦП
adc_with_pre = [repmat(adc(1), precount, 1); adc];
dcgain2 = prod(sum(wideNotch.Numerator, 2) ./ sum(wideNotch.Denominator, 2));
filtered_with_pre = filter(wideNotch, adc_with_pre)/dcgain2;
adc_filtered = filtered_with_pre(precount+1:end);

adc_volt_filtered = filter(wideNotch, adc_volt)/dcgain2;

adc_volt_twice_filtered = filter(wideNotch150, adc_volt_filtered)/dcgain150hz;

t3=(-precount:numel(adc)-1)'/fs;

figure
plot(t2, raw2, 'Color', [0.65 0.75 1]) % строим исходный сигнал 
hold on
plot (t2, useful2, 'k', 'LineWidth', 1.5) % строим идеальный сигнал 
plot(t2, filtered2, 'r', 'LineWidth', 1) % строим фильтрованный сигнал 
hold off

xlim([20 20.5])  % зум во времени 20-20.5 секунд 

grid on
xlabel('Время, с')
ylabel('Сигнал')
legend('С наводкой', 'Полезный сигнал', 'После фильтра')

figure % реальные данные с АЦП
plot (t_csv, adc, 'Color', [0.45 0.35 0.5])
hold on
plot(t_csv, adc_filtered, 'r', 'LineWidth', 1)
hold off
grid on
xlabel('Время, с')
ylabel('Код АЦП')
title('Фильтрация данных АЦП')

figure
plot(t_csv_volt, adc_volt, 'r', 'LineWidth', 1)
hold on
plot(t_csv_volt, adc_volt_filtered, 'k', 'LineWidth', 1.5)
plot(t_csv_volt, adc_volt_twice_filtered, 'b', 'LineWidth', 1.8)
hold off
grid on
xlabel('Время, с')
ylabel('Напряжение, В')
title('Фильтрация реального сигнала')

figure
plot(t3, adc_with_pre, 'r', 'LineWidth',1)

step_in = 0.3*ones(size(t2)); % создаем постоянный сигнал с ампл. 0.3 из массива единиц, размером с t2
step_in(t2 >= 10) = 4; % все отчеты после 10с = 0.45 (получился скачок 0.3 -> 0.45)
step_out = filter(wideNotch, step_in)/dcgain; % пропускаем через фильтр

figure
plot(t2, step_in, 'k', t2, step_out, 'r', 'LineWidth', 1)
xlim([9.5 18])

grid on
xlabel('Время, с')
ylabel('Сигнал')
legend('Вход', 'После филтра')
title('Реакция фильтра на скачок')

afterstep = t2 >= 10 & t2 < 12;
fprintf('Всплеск после скачка: %.6f B\n', max(step_out(afterstep)))

% IIR
delay = 32;
rho = 0.85;  % управляет шириной провалов

bNarrow = zeros(1, delay+1);
aNarrow = zeros(1, delay+1);

bNarrow(1)   = (1+rho)/2;
bNarrow(end) = (1+rho)/2;

aNarrow(1)   = 1;
aNarrow(end) = rho;

[Hnarrow, fnarrow] = freqz(bNarrow, aNarrow, 131072, fs);
narrow_out = filter(bNarrow, aNarrow, adc_volt);

disp('Коэффициенты B IIR:')
disp(bNarrow)

disp('Коэффициенты A IIR:')
disp(aNarrow)

% вручную подставляем отчеты в формулу фильтра y[n] =
% 0.925*(x[n]+x[n-32])-0.85*y[n-32], формулу умножаем на 32768: T  = 30310*(x[n]+x[n-32])-27852*y[n-32]
S = int64(32768);
K = int64(30310); % 32768 * К = 32768*0.925 из полученных коэффициентов
R = int64(27852); % 32768 * r = 32768*0.8.5
half = int64(16384);

xCode = int64(adc(:));
yFixed = zeros(size(xCode),'int64'); % инициализация массива отфильтрованных кодов

for n = 1:numel(xCode)
    if n > delay
        xPast = xCode(n-delay);
        yPast = yFixed(n-delay);
    else
        xPast = int64(0);
        yPast = int64(0);
    end

    T = K*(xCode(n) + xPast) - R * yPast; % умноженное на 32768 уравнение

    if T >= 0
        yFixed(n) = idivide(T + half, S, 'floor'); % делим на 32768 и округляем
    else
        yFixed(n) = -idivide(-T + half, S, 'floor');
    end
end

yIdeal = filter(bNarrow, aNarrow, adc(:));
difference = double(yFixed) - yIdeal;

figure
plot(t_csv, yIdeal, 'k')
hold on
plot(t_csv, double(yFixed), 'r')
hold off
grid on
legend('Дробные коэффициенты', 'Целочисленный расчёт')

fprintf('Максимальная разница: %.3f кода АЦП\n', ...
        max(abs(difference)));

figure
plot(fnarrow, 20*log10(max(abs(Hnarrow), 1e-12)))
xlim([47 53])
ylim([-80 2])
grid on
xlabel('Частота, Гц')
ylabel('Усиление, дБ')
title('Узкий провал IIR-гребёнки около 50 Гц')

figure
plot(t_csv_volt, adc_volt, 'r')
hold on
plot(t_csv_volt, narrow_out, 'b', 'LineWidth', 1.5)
hold off
xlim([9.5 9.8])
grid on
xlabel('Время, с')
ylabel('Напряжение источника, В')
legend('До фильтра', 'Гребенчатый фильтр IIR')

fprintf('минимальный отсчет: %.3f', min(yFixed));
fprintf('максимальный отсчет: %.3f', max(yFixed));

% Спектр сигнала до фильтра и после %
part = t_csv_volt >= 0 & t_csv_volt < 12;

before = detrend(adc_volt(part)); % убираем постоянную составляющую
after = detrend(adc_volt_filtered(part));
after2 = detrend(adc_volt_twice_filtered(part));
afterIIR = detrend(narrow_out(part));

N = numel(before); % номера точек. Их столько, сколько значений
window = hann(N); % Создаем окно Ханна, чтобы убрать перепады при начале и конце записи
freq = (0:floor(N/2))'*fs/N; % все отчеты окургляем в меньшую сторону (floor). Частоты идут от 0 до половины 1.6Кгц, получается 1600 отчетов за секунду, чтобы выполнялась теорема Котельникова

spec_before = fft(before .* window); % умножаем отсчеты на веса, берем преобразование Фурье, получаем амплитуды и фазы
spec_after  = fft(after .* window);
spec_after2 = fft(after2 .* window);
spec_afterIIR = fft(afterIIR .* window);

amp_before = 2*abs(spec_before(1:numel(freq)))/sum(window); % берем половину спектра, чтобы отбросить зеркальное потворение, abs берет амплитуду, умножаем на 2, восстанавливая после отброса половины спектра и делим на сумму всех весов, учитывая так ослабление от окна Ханна
amp_after = 2*abs(spec_after(1:numel(freq)))/sum(window);
amp_after2 = 2*abs(spec_after2(1:numel(freq)))/sum(window);
amp_after_IIR = 2*abs(spec_afterIIR(1:numel(freq)))/sum(window);

figure
tiledlayout(4,1) % 2 ряда и 1 столбец графиков

nexttile
plot(freq, amp_before, 'r', 'LineWidth', 1)
grid on
xlim([0 1600])
ylim([0 8])
xlabel('Частота, Гц')
ylabel('Амплитуда колебаний, В')
legend('До фильтра', 'После фильтра')
title('Частоты колебаний на ровном участке')

nexttile
plot(freq, amp_after, 'k', 'LineWidth', 1)
grid on
xlim([0 1600])
ylim([0 8])
xlabel('Частота, Гц')
ylabel('Амплитуда колебаний, В')

nexttile
plot(freq, amp_after2, 'b', 'LineWidth', 1)
grid on
xlim([0 1600])
ylim([0 8])
xlabel('Частота, Гц')
ylabel('Амплитуда колебаний, В')

nexttile
plot(freq, amp_after_IIR, 'k', 'LineWidth', 1)
grid on
xlim([0 1600])
ylim([0 8])
xlabel('Частота, Гц')
ylabel('Амплитуда колебаний, В')

