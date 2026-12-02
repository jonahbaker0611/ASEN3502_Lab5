
load('lab5_gnss.mat');

%satellite measurements 
idx = obs.t_hr == 16;
epoch_data = obs(idx,:);

sats = [epoch_data.SatX, epoch_data.SatY, epoch_data.SatZ];
P = epoch_data.C1C_corr;

% init position guess
p0 = lla2ecef_simple(40, -105, 0);

theta0 = [p0; 0];

zero_iono = @(sats,p) zeros(size(sats,1),1);

cost_function = @(theta) gps_cost(theta, sats, P, zero_iono);

opts=optimset('TolX',1e-3,'TolFun',1e-8,'MaxFunEvals',5000,'MaxIter',2000);

tic;
[optitheta,J_min,exitflag,output] = fminsearch(cost_function,theta0,opts);
runtime = toc;

fprintf('X position: %.3f m\n', optitheta(1));
fprintf('Y position: %.3f m\n', optitheta(2));
fprintf('Z position: %.3f m\n', optitheta(3));
fprintf('Clock offset: %.10f m\n',optitheta(4));
fprintf('Minimum cost: %.6f m^2\n', J_min);

position_error = optitheta(1:3) - NIST.p_true(:);

[lat, lon, h] = ecef2lla_simple(NIST.p_true);

E = enu_matrix(lat,lon);

enu_error = E * position_error;

fprintf('east error: %.3fm\n', enu_error(1));
fprintf('north error: %.3fm\n', enu_error(2));
fprintf('up error: %.3fm\n', enu_error(3));

fprintf('Runtime: %.4f s\n',runtime);
fprintf('Exit flag: %d\n',exitflag);
fprintf('Iterations: %d\n',output.iterations);
fprintf('Function evaluations: %d\n',output.funcCount);