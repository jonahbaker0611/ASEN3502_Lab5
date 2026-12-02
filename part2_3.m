%same stuff from 2.2
load('lab5_gnss.mat');
load('lab5_nist_vtec.mat');

idx = obs.t_hr == 16;
epoch_data = obs(idx,:);

sats = [epoch_data.SatX, epoch_data.SatY, epoch_data.SatZ];
P = epoch_data.C1C_corr;

%set our intial guesses
t_span = (nist_vtec.t_hr >= 14) & (nist_vtec.t_hr <= 18);

p0 = lla2ecef_simple(40, -105, 0);

theta0 = [p0; 0];

[a,r2] = linear_regression(nist_vtec.t_hr(t_span),nist_vtec.vtec(t_span));

%define our iono and tec model
tec_model = @(t) a(1) + a(2)*t;
iono_model = @(sats,p) iono_delay(elevation_deg(sats,p),tec_model(16));

%define the model
real_cost = @(theta) gps_cost(theta,sats,P,iono_model);

%optimize the model
opts=optimset('TolX',1e-3,'TolFun',1e-8,'MaxFunEvals',5000,'MaxIter',2000);
[opti_theta,min_cost]=fminsearch(real_cost,theta0,opts);

%find error
position_error = opti_theta(1:3) - NIST.p_true(:);

%mess with error to put it into enu
[lat,lon,h] = ecef2lla_simple(NIST.p_true);
E = enu_matrix(lat,lon);
enu_error = E * position_error;

%print results
fprintf('east error: %.3fm\n', enu_error(1));
fprintf('north error: %.3fm\n', enu_error(2));
fprintf('up error: %.3fm\n', enu_error(3));
fprintf('min cost: %.5fm\n', min_cost);
fprintf('Clock offset: %.6f m\n', opti_theta(4));

%calculate 3d error
error_3d=norm(enu_error);

%convert to lat and long
[lat,lon,h] = ecef2lla_simple(opti_theta(1:3));

%print lat and long

fprintf('Latitude: %.6f degrees\n',lat);
fprintf('Longitude: %.6f degrees\n',lon);
fprintf('Altitude: %.3f m\n',h);
