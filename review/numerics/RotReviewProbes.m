classdef RotReviewProbes < matlab.unittest.TestCase
%ROTREVIEWPROBES Numerics-review probes, group ROTATION / ATTITUDE / NAV / BCRS.
%   Run with the referenceSystem distribution folder on the path (MEX built,
%   bundled "sofa" provider only; no SPICE kernels needed).
%   Each method prints one line starting 'PROBE <name>:'.
%   N_/R_ probes are written to FAIL while the suspected defect exists.
%   CLAIM_ probes check documented accuracy claims and should PASS if the
%   claim holds.

    methods (Test)

        function N_rot_eulerLockBranchRebuild(testCase)
            % ORACLE: round trip. The input matrix R is the truth; the help of
            % eulerSequenceFromRotation says that at gimbal lock "the matrix
            % rebuilt from these angles is still exact" and rollPitchYawFromRotation
            % says that within the 1e-7 threshold "the rebuilt matrix stay[s]
            % exact". Tolerance 1e-14 (tens of ulp; the claim is a few ulp).
            % Case: second angle 0.99e-7 rad from its singular value (inside the
            % default LockTolerance 1e-7), all 12 sequences, both singular
            % values, three first/third angle pairs. Control: 2e-7 rad (outside
            % the threshold, generic formulas), which must also be exact.
            % Python model of the same algorithm predicts lock-branch rebuild
            % error up to ~2*c = 2e-7 (rotation-angle error up to 2*c rad).
            ws = warning('off', 'referenceSystem:eulerSequenceFromRotation:gimbalLock');
            restoreWarning = onCleanup(@() warning(ws));
            c = referenceSystem.attitudeConvention();      % geodetic, intrinsic
            sequences = ["ZYX", "XYZ", "YZX", "ZXY", "XZY", "YXZ", ...
                "ZXZ", "XYX", "YZY", "ZYZ", "XZX", "YXY"];
            firstAngle = [0.3, 1.2, -2.5];
            thirdAngle = [-0.7, 2.0, 0.4];
            worstLock = 0;
            worstClear = 0;
            lockSeen = 0;
            for s = sequences
                c.sequence = s;
                letters = char(s);
                for offset = [0.99e-7, 2e-7]
                    for branch = [1, -1]
                        if letters(1) == letters(3)
                            if branch > 0
                                second = offset;
                            else
                                second = pi - offset;
                            end
                        else
                            second = branch*(pi/2 - offset);
                        end
                        angles = [firstAngle; repmat(second, 1, 3); thirdAngle];
                        R = referenceSystem.rotationFromEulerSequence(angles, ...
                            'Convention', c);
                        [back, info] = referenceSystem.eulerSequenceFromRotation(R, ...
                            'Convention', c);
                        rebuilt = referenceSystem.rotationFromEulerSequence(back, ...
                            'Convention', c);
                        e = max(abs(rebuilt - R), [], 'all');
                        if offset < 1e-7
                            worstLock = max(worstLock, e);
                            lockSeen = lockSeen + info.lockCount;
                        else
                            worstClear = max(worstClear, e);
                        end
                    end
                end
            end
            fprintf(['PROBE N_rot_eulerLockBranchRebuild: lock branch (c = 9.9e-8) ', ...
                'max|R_rebuilt - R| = %.3e, generic branch (c = 2e-7) %.3e, ', ...
                'pages flagged as lock %d of 72\n'], worstLock, worstClear, lockSeen);
            testCase.verifyEqual(lockSeen, 72, 'lock branch did not run');
            testCase.verifyLessThan(worstClear, 1e-14);
            testCase.verifyLessThan(worstLock, 1e-14, ...
                'gimbal-lock resolution does not rebuild R exactly');
        end

        function N_rot_rollPitchYawNearVertical(testCase)
            % ORACLE: round trip through rotationFromRollPitchYaw. Claim in
            % rollPitchYawFromRotation ACCURACY: within the 1e-7 threshold of
            % vertical pitch "the rebuilt matrix stay[s] exact". Tolerance 1e-14.
            % Measures the rotation angle between rebuilt and input matrices.
            ws = warning('off', 'referenceSystem:eulerSequenceFromRotation:gimbalLock');
            restoreWarning = onCleanup(@() warning(ws));
            rpy = [-0.7; pi/2 - 0.99e-7; 0.3];          % roll, pitch, yaw (rad)
            R = referenceSystem.rotationFromRollPitchYaw(rpy);
            back = referenceSystem.rollPitchYawFromRotation(R);
            R2 = referenceSystem.rotationFromRollPitchYaw(back);
            M = R2.'*R;
            angleError = norm([M(2,3) - M(3,2); M(3,1) - M(1,3); M(1,2) - M(2,1)])/2;
            fprintf(['PROBE N_rot_rollPitchYawNearVertical: pitch 0.99e-7 rad ', ...
                'from 90 deg, rebuilt-vs-input rotation angle %.3e rad, ', ...
                'max|dR| %.3e\n'], angleError, max(abs(R2 - R), [], 'all'));
            testCase.verifyLessThan(max(abs(R2 - R), [], 'all'), 1e-14);
        end

        function N_rot_orbitFrameNearRadialOrthogonality(testCase)
            % ORACLE: invariant R*R' = I. Help of rotationGcrsToOrbitFrame:
            % "Exact to machine precision ... max|R'R - I| = 3.3e-16"; states
            % are accepted down to |r x v|/(|r||v|) = 1e-12. Tolerance 1e-14.
            % Case: 500 random states at sine 1e-10 (accepted, not refused).
            % Python model (same IEEE operations) predicts ~5e-7.
            rngState = rng;
            restoreRng = onCleanup(@() rng(rngState));
            rng(20261203, 'twister');
            sine = 1e-10;
            n = 500;
            rDir = randn(3, n);
            rDir = rDir./vecnorm(rDir);
            u = randn(3, n);
            u = u - sum(u.*rDir, 1).*rDir;
            u = u./vecnorm(u);
            r = 6.9e6*rDir;
            v = 7.5e3*(sqrt(1 - sine^2)*rDir + sine*u);
            [R, info] = referenceSystem.rotationGcrsToOrbitFrame(r, v, 'Frame', "RSW");
            residual = max(abs(pagemtimes(R, 'none', R, 'transpose') - eye(3)), [], 'all');
            fprintf(['PROBE N_rot_orbitFrameNearRadialOrthogonality: sine of ', ...
                'plane angle %.2e..%.2e, max|R*R'' - I| = %.3e\n'], ...
                min(info.sineOfPlaneAngle), max(info.sineOfPlaneAngle), residual);
            testCase.verifyLessThan(residual, 1e-14);
        end

        function R_rot_imuGapInOneGyro(testCase)
            % ORACLE: documented behaviour. graceFoImuIncrements refuses a gap
            % above MaximumGap (default 1 s) with ...:gapTooLarge, because
            % "interpolating across it would report the spacecraft's motion
            % over the gap as a measurement of it". The check reads only the
            % common grid (gyro 1's tags). Case: remove 41 consecutive gyro-2
            % records (about 5 s) from the shipped fixture; gyros 1 and 3 are
            % intact. Expected: gapTooLarge. Defect: silent pchip across the gap.
            root = fileparts(which("setupReferenceSystem"));
            imu = referenceSystem.readImu1b(fullfile(root, "test", "fixtures", ...
                "imu1bGraceC.txt"));
            index2 = find(imu.gyroId == 2);
            keep = true(numel(imu.gyroId), 1);
            keep(index2(400:440)) = false;
            imu.epoch = referenceSystem.daySecondToEpoch( ...
                [imu.epoch.day(keep), imu.epoch.sec(keep)], "GPS");
            imu.gyroId = imu.gyroId(keep);
            imu.filteredAngle = imu.filteredAngle(keep);
            imu.qualityFlag = imu.qualityFlag(keep);
            t = (imu.epoch.day - imu.epoch.day(1))*86400 + ...
                (imu.epoch.sec - imu.epoch.sec(1));
            gap2 = max(diff(sort(t(imu.gyroId == 2))));
            threw = false;
            try
                [~, ~, info] = referenceSystem.graceFoImuIncrements(imu);
                fprintf(['PROBE R_rot_imuGapInOneGyro: NO ERROR; gyro-2 source ', ...
                    'gap %.3f s interpolated silently, info.largestGap = %.3f s\n'], ...
                    gap2, info.largestGap);
            catch err
                threw = strcmp(err.identifier, ...
                    'referenceSystem:graceFoImuIncrements:gapTooLarge');
                fprintf('PROBE R_rot_imuGapInOneGyro: gyro-2 gap %.3f s, error %s\n', ...
                    gap2, err.identifier);
            end
            testCase.verifyTrue(threw, ...
                'a gap in one gyro series is interpolated without notice');
        end

        function CLAIM_rot_integrateAttitudeOrder(testCase)
            % ORACLE: closed-form coning motion (help of integrateAttitude):
            %   q(t) = [cos(b/2); sin(b/2)cos(Wt); sin(b/2)sin(Wt); 0]
            %   w(t) = W[-sin b sin Wt; sin b cos Wt; -(1-cos b)]
            % and exact increments as the closed-form integral of w.
            % Claims: integrateAttitude O(dt^2), 8.63e-06/2.16e-06/5.39e-07/
            % 1.35e-07 rad at dt 0.02..0.0025 s over 2 s (b = 3 deg, W = pi/2);
            % integrateAttitudeIncrements O(dt^3), 7.22e-09/8.95e-10/1.11e-10/
            % 1.39e-11 rad. RK4 agrees with rotationVector to < 1e-11 rad.
            % Tolerances: order within +-0.1; values RelTol 2 %.
            beta = deg2rad(3);
            spin = pi/2;
            T = 2;
            hp = @(a, b) [a(1)*b(1) - a(2:4).'*b(2:4); ...
                a(1)*b(2:4) + b(1)*a(2:4) + cross(a(2:4), b(2:4))];
            vecOf = [0 1 0 0; 0 0 1 0; 0 0 0 1];
            angleBetween = @(q, qt) 2*atan2(norm(vecOf*hp([qt(1); -qt(2:4)], q)), ...
                abs([1 0 0 0]*hp([qt(1); -qt(2:4)], q)));
            qTrue = @(tt) [cos(beta/2); sin(beta/2)*cos(spin*tt); ...
                sin(beta/2)*sin(spin*tt); 0];
            dts = [0.02, 0.01, 0.005, 0.0025];
            errRate = zeros(size(dts));
            errIncr = zeros(size(dts));
            rkGap = NaN;
            for k = 1:numel(dts)
                n = round(T/dts(k));
                t = (0:n)*dts(k);
                omega = spin*[-sin(beta)*sin(spin*t); sin(beta)*cos(spin*t); ...
                    -(1 - cos(beta))*ones(1, n+1)];
                ep = referenceSystem.daySecondToEpoch([repmat(60000, n+1, 1), t.'], "TAI");
                q = referenceSystem.integrateAttitude(qTrue(0), omega, ep);
                errRate(k) = angleBetween(q(:, end), qTrue(t(end)));
                dTheta = [sin(beta)*(cos(spin*t(2:end)) - cos(spin*t(1:end-1))); ...
                    sin(beta)*(sin(spin*t(2:end)) - sin(spin*t(1:end-1))); ...
                    -(1 - cos(beta))*spin*diff(t)];
                qi = referenceSystem.integrateAttitudeIncrements(qTrue(0), dTheta, ep);
                errIncr(k) = angleBetween(qi(:, end), qTrue(t(end)));
                if k == 2
                    qrk = referenceSystem.integrateAttitude(qTrue(0), omega, ep, ...
                        'Method', "rungeKutta4");
                    rkGap = angleBetween(qrk(:, end), q(:, end));
                end
            end
            orderRate = log2(errRate(1:end-1)./errRate(2:end));
            orderIncr = log2(errIncr(1:end-1)./errIncr(2:end));
            fprintf(['PROBE CLAIM_rot_integrateAttitudeOrder: rate errors [%s] rad ', ...
                'order [%s]; increment errors [%s] rad order [%s]; RK4-vs-RV %.2e rad\n'], ...
                sprintf('%.3e ', errRate), sprintf('%.2f ', orderRate), ...
                sprintf('%.3e ', errIncr), sprintf('%.2f ', orderIncr), rkGap);
            testCase.verifyEqual(orderRate, 2*ones(1, 3), 'AbsTol', 0.1);
            testCase.verifyEqual(orderIncr, 3*ones(1, 3), 'AbsTol', 0.1);
            testCase.verifyEqual(errRate, [8.63e-06, 2.16e-06, 5.39e-07, 1.35e-07], ...
                'RelTol', 0.02);
            testCase.verifyEqual(errIncr, [7.22e-09, 8.95e-10, 1.11e-10, 1.39e-11], ...
                'RelTol', 0.02);
            testCase.verifyLessThan(rkGap, 1e-11);
        end

        function CLAIM_rot_interpolationOrder(testCase)
            % ORACLE: known smooth attitude q(t) = exp(phi(t)/2),
            %   phi = [0.3 sin(0.7t); 0.2 cos(0.5t) + 0.1 t; 0.25 t] rad,
            % sampled at node spacing h on [0, 8] s; error = rotation angle
            % between interpolant and truth at 401 queries in [2, 6] s (interior)
            % and 51 queries in the first interval. Expected: SLERP O(h^2)
            % everywhere, SQUAD O(h^3) in the interior (Python model of the
            % same algorithm: slerp 4.450e-3/1.117e-3/2.790e-4 rad, squad
            % 2.085e-4/2.526e-5/3.143e-6 rad at h = 0.5/0.25/0.125 s) but only
            % O(h^2) in the first interval (s_1 = q_1). Node reproduction:
            % help claims 1.1e-16; tolerance 1e-15.
            phiOf = @(t) [0.3*sin(0.7*t); 0.2*cos(0.5*t) + 0.1*t; 0.25*t];
            qOf = @(t) [cos(norm(phiOf(t))/2); ...
                phiOf(t)*(sin(norm(phiOf(t))/2)/norm(phiOf(t)))];
            hp = @(a, b) [a(1)*b(1) - a(2:4).'*b(2:4); ...
                a(1)*b(2:4) + b(1)*a(2:4) + cross(a(2:4), b(2:4))];
            vecOf = [0 1 0 0; 0 0 1 0; 0 0 0 1];
            angleBetween = @(q, qt) 2*atan2(norm(vecOf*hp([qt(1); -qt(2:4)], q)), ...
                abs([1 0 0 0]*hp([qt(1); -qt(2:4)], q)));
            spacing = [0.5, 0.25, 0.125];
            errSlerp = zeros(size(spacing));
            errSquad = errSlerp;
            errSquadEnd = errSlerp;
            nodeError = 0;
            for k = 1:numel(spacing)
                tn = 0:spacing(k):8;
                Q = cell2mat(arrayfun(qOf, tn, 'UniformOutput', false));
                nodeEpoch = referenceSystem.daySecondToEpoch( ...
                    [repmat(60000, numel(tn), 1), tn.'], "TAI");
                tq = linspace(2, 6, 401);
                te = linspace(0, spacing(k), 51);
                queryEpoch = referenceSystem.daySecondToEpoch( ...
                    [repmat(60000, numel(tq), 1), tq.'], "TAI");
                endEpoch = referenceSystem.daySecondToEpoch( ...
                    [repmat(60000, numel(te), 1), te.'], "TAI");
                qs = referenceSystem.interpolateQuaternions(Q, nodeEpoch, queryEpoch);
                qq = referenceSystem.interpolateQuaternions(Q, nodeEpoch, queryEpoch, ...
                    'Method', "squad");
                qe = referenceSystem.interpolateQuaternions(Q, nodeEpoch, endEpoch, ...
                    'Method', "squad");
                qn = referenceSystem.interpolateQuaternions(Q, nodeEpoch, nodeEpoch, ...
                    'Method', "squad");
                nodeError = max(nodeError, max(abs(qn - Q), [], 'all'));
                for j = 1:numel(tq)
                    truth = qOf(tq(j));
                    errSlerp(k) = max(errSlerp(k), angleBetween(qs(:, j), truth));
                    errSquad(k) = max(errSquad(k), angleBetween(qq(:, j), truth));
                end
                for j = 1:numel(te)
                    errSquadEnd(k) = max(errSquadEnd(k), angleBetween(qe(:, j), qOf(te(j))));
                end
            end
            fprintf(['PROBE CLAIM_rot_interpolationOrder: slerp [%s] rad, squad ', ...
                'interior [%s] rad, squad first interval [%s] rad, node error %.2e\n'], ...
                sprintf('%.3e ', errSlerp), sprintf('%.3e ', errSquad), ...
                sprintf('%.3e ', errSquadEnd), nodeError);
            testCase.verifyEqual(log2(errSlerp(1:2)./errSlerp(2:3)), [2 2], 'AbsTol', 0.1);
            testCase.verifyGreaterThan(log2(errSquad(1:2)./errSquad(2:3)), [2.8 2.8]);
            testCase.verifyLessThan(nodeError, 1e-15);
        end

        function CLAIM_rot_quaternionAndAxisAngleNear180(testCase)
            % ORACLE: round trip and the input angle/axis. Claims:
            % quaternionFromRotation round trip 4.4e-16 within 1e-8 rad of
            % 180 deg; axisAngleFromRotation angle 4.4e-16 rad, axis 5.6e-16,
            % from 1e-9 to pi-1e-9. Tolerance 2e-15.
            rngState = rng;
            restoreRng = onCleanup(@() rng(rngState));
            rng(7, 'twister');
            axis0 = randn(3, 200);
            axis0 = axis0./vecnorm(axis0);
            angle0 = [pi - logspace(-9, -2, 100), logspace(-9, -2, 100)];
            R = referenceSystem.rotationFromAxisAngle(axis0, angle0);
            q = referenceSystem.quaternionFromRotation(R);
            R2 = referenceSystem.rotationFromQuaternion(q);
            [axis1, angle1] = referenceSystem.axisAngleFromRotation(R);
            roundTrip = max(abs(R2 - R), [], 'all');
            angleErr = max(abs(angle1 - angle0));
            axisErr = max(vecnorm(axis1 - axis0));
            normErr = max(abs(vecnorm(q) - 1));
            fprintf(['PROBE CLAIM_rot_quaternionAndAxisAngleNear180: R->q->R %.2e, ', ...
                'angle %.2e rad, axis %.2e, |q|-1 %.2e\n'], roundTrip, angleErr, ...
                axisErr, normErr);
            testCase.verifyLessThan([roundTrip, angleErr, axisErr, normErr], 2e-15);
        end

        function CLAIM_rot_bcrsScaleSignAndRoundTrip(testCase)
            % ORACLE: IERS Conventions (2010) Eq. (11.19) form (equal-TDB
            % slicing): r_BCRS = r_GCRS (1 - U/c^2 - L_C) - (v.r) v / (2c^2),
            % so |r_B|/|r_G| - 1 = -(U/c^2 + L_C) up to the Lorentz term
            % (|.| <= v^2/(2c^2) = 5e-9) and the acceleration terms (< 1e-12).
            % Also: Scale "tdbCompatible" minus "tcbCompatible" = -L_C*r to
            % O(L_C*1.5e-8) relative (< 1e-8 m here); round trip claimed
            % 9.3e-10 m, tolerance 1e-8 m. Bundled "sofa" provider only.
            t = referenceSystem.datetimeToEpoch(datetime(2023, 3, 1), "TT");
            station = [4517590; 837897; 4442892];
            [b, ~, info] = referenceSystem.gcrsToBcrs(station, [], t, Scale = "tdbCompatible");
            bTcb = referenceSystem.gcrsToBcrs(station, [], t, Scale = "tcbCompatible");
            back = referenceSystem.bcrsToGcrs(b, [], t, Scale = "tdbCompatible");
            k = referenceSystem.iersConstants();
            expected = -(info.externalPotential/k.speedOfLight^2 + k.lc);
            relative = norm(b)/norm(station) - 1;
            scaleDiff = norm((b - bTcb) + k.lc*bTcb);
            roundTrip = norm(back - station);
            fprintf(['PROBE CLAIM_rot_bcrsScaleSignAndRoundTrip: |rB|/|rG|-1 = %.4e ', ...
                '(expected %.4e +- 6e-9), |dScale + L_C r| = %.2e m, round trip %.2e m\n'], ...
                relative, expected, scaleDiff, roundTrip);
            testCase.verifyEqual(relative, expected, 'AbsTol', 6e-9);
            testCase.verifyLessThan(scaleDiff, 1e-8);
            testCase.verifyLessThan(roundTrip, 1e-8);
        end

    end
end
