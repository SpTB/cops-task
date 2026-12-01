function cap = getCoPsBonusCapx(nTrials,pay)
% Resolve a fixed session cap or a cap scaled by nominal paid-trial hours.
pay = resolveCoPsPayx(pay);
validateattributes(nTrials,{'numeric'},{'scalar','real','finite','integer','nonnegative'});
hours = double(nTrials)/pay.trials_per_hour;
dollars = pay.max_bonus_dollar;
if strcmp(pay.mode,'per_hour')
    dollars = dollars*hours;
end
cents = dollars*100;
if abs(cents-round(cents)) <= 16*eps(max(1,abs(cents)))
    cents = round(cents);
end
cap = struct('equivalentHours',hours,'maxBonusDollarsUnrounded',dollars, ...
    'maxBonusCents',floor(cents),'maxBonusDollars',floor(cents)/100);
end
