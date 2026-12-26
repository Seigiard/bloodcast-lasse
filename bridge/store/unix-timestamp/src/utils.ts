import { getPreferenceValues } from '@raycast/api';

type TimestampFormat = 'seconds' | 'milliseconds';

interface Preferences {
  format: TimestampFormat;
}

function getMultiplier(): number {
  const { format } = getPreferenceValues<Preferences>();
  const multiplierMap: Record<TimestampFormat, number> = {
    seconds: 1000,
    milliseconds: 1,
  };
  const multiplier = multiplierMap[format];
  return multiplier;
}

export function getCurrentTimestamp(): number {
  const multiplier = getMultiplier();
  const timestamp = Math.floor(Date.now() / multiplier);
  return timestamp;
}
