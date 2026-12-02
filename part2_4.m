load('lab5_gnss.mat');
load('lab5_nist_vtec.mat');

% get the times
t_window = unique(obs.t_hr(obs.t_hr >= 14 & obs.t_hr <= 18));

%TEC model
t_span = (nist_vtec.t_hr >= 14) & (nist_vtec.t_hr <= 18);

[a,r2] = linear_regression(nist_vtec.t_hr(t_span),nist_vtec.vtec(t_span));

tec_model = @(t) a(1) + a(2)*t;

%define our init guesses
zero_iono = @(sats,p) zeros(size(sats,1),1);
p0 = lla2ecef_simple(40, -105, 0);
theta0 = [p0; 0];


%options:
opts=optimset('TolX',1e-3,'TolFun',1e-8,'MaxFunEvals',5000,'MaxIter',2000);

%define true position for error calculations
[lat,lon,h] = ecef2lla_simple(NIST.p_true);
E = enu_matrix(lat,lon);

for k=1:length(t_window)

    %grab data at time=k
idx = obs.t_hr == t_window(k);
    epoch_data = obs(idx,:);

    sats = [epoch_data.SatX, epoch_data.SatY, epoch_data.SatZ];
    P = epoch_data.C1C_corr;

%first we calculate the fake cost function not accounting for the iono
%delay stuff
    %fake cost function from 2.2:
fake_cost_function = @(theta) gps_cost(theta,sats,P,zero_iono);

%optimize cost function
[optitheta,J_min] = fminsearch(fake_cost_function,theta0,opts);

%store value in finaltheta
finaltheta(k,:) = [optitheta', J_min];

%get enu errors
position_error = optitheta(1:3) - NIST.p_true(:);
E = enu_matrix(lat,lon);
enu_error = E * position_error;
enu_uncorrected(k,:) = enu_error';

%now we calculate the real cost function, using the iono delay stuff:

%define extra model
iono_model = @(sats,p) iono_delay(elevation_deg(sats,p),tec_model(t_window(k)));

%real cost function
real_cost = @(theta) gps_cost(theta,sats,P,iono_model);

%optmimize
[real_theta,real_J_min]=fminsearch(real_cost,theta0,opts);

%find error and convert
real_position_error = real_theta(1:3) - NIST.p_true(:);
real_enu_error = E * real_position_error;
enu_corrected(k,:) = real_enu_error';

end
%plot errors over time:
figure;
plot(t_window,enu_uncorrected(:,1))
hold on
plot(t_window,enu_corrected(:,1))

xlabel('Time (UTC hours)')
ylabel('East Position Error (m)')
title('East Position Error vs Time')
legend('Uncorrected','TEC Corrected')
grid on

figure;
plot(t_window,enu_uncorrected(:,2))
hold on
plot(t_window,enu_corrected(:,2))

xlabel('Time (UTC hours)')
ylabel('North Position Error (m)')
title('North Position Error vs Time')
legend('Uncorrected','TEC Corrected')
grid on


figure;
plot(t_window,enu_uncorrected(:,3))
hold on
plot(t_window,enu_corrected(:,3))

xlabel('Time (UTC hours)')
ylabel('Up Position Error (m)')
title('Up Position Error vs Time')
legend('Uncorrected','TEC Corrected')
grid on

%find RMS fake errors
horizontalRMS = sqrt(mean(enu_uncorrected(:,1).^2 + enu_uncorrected(:,2).^2));
verticalRMS = sqrt(mean(enu_uncorrected(:,3).^2));
RMS3d=sqrt(mean(enu_uncorrected(:,1).^2 + enu_uncorrected(:,2).^2 +enu_uncorrected(:,3).^2));

%now the real ones
real_horizontalRMS = sqrt(mean(enu_corrected(:,1).^2 + enu_corrected(:,2).^2));
real_verticalRMS = sqrt(mean(enu_corrected(:,3).^2));
real_RMS3d=sqrt(mean(enu_corrected(:,1).^2 + enu_corrected(:,2).^2 +enu_corrected(:,3).^2));

%put them in a table
RMS_table = table( [horizontalRMS; verticalRMS; RMS3d],  [real_horizontalRMS; real_verticalRMS; real_RMS3d],  'VariableNames', {'Uncorrected','TEC_Corrected'},  'RowNames', {'Horizontal','Vertical','3D'});

disp(RMS_table)

%__________________________________________________________________________
%test the model at 3:00UTC, super far outside training data

%grab epoch data
idx = obs.t_hr == 3;
epoch_data = obs(idx,:);

%reuse from earlier to set sats and P
 sats = [epoch_data.SatX, epoch_data.SatY, epoch_data.SatZ];
    P = epoch_data.C1C_corr;

%set our uncorrected cost function
three_am_cost_function = @(theta) gps_cost(theta,sats,P,zero_iono);

%optimize uncorrected cost function
[three_am_theta,three_am_J_min] = fminsearch(three_am_cost_function,theta0,opts);

%now we do the same but with a corrected model,
iono_model_3am = @(sats,p) iono_delay(elevation_deg(sats,p),tec_model(3));

%real cost function
corrected_cost_3am = @(theta) gps_cost(theta,sats,P,iono_model_3am);

%optimize
[corrected_3am_theta,corrected_3am_Jmin]=fminsearch(corrected_cost_3am,theta0,opts);

%compare errors
uncorrected_3am_position_error = three_am_theta(1:3) - NIST.p_true(:);
uncorrected_3am_enu_error = E * uncorrected_3am_position_error;

corrected_3am_position_error = corrected_3am_theta(1:3) - NIST.p_true(:);
corrected_3am_enu_error = E * corrected_3am_position_error;

%turn those into 3d errors
uncorrected_3am = norm(uncorrected_3am_enu_error);
corrected_3am = norm(corrected_3am_enu_error);

%print them
fprintf('Uncorrected 3am 3D error: %.3f m\n', uncorrected_3am);
fprintf('Corrected 3D 3am error: %.3f m\n', corrected_3am);


