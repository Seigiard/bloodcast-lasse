import { Action, ActionPanel, List } from "@raycast/api";

type Arguments = { duration: string; playbackSpeed: string };

function convertSecondsToTime(seconds: number): string {
  const hours = Math.floor(seconds / 3600);
  const minutes = Math.floor((seconds % 3600) / 60);
  return [hours, minutes, seconds % 60].map((part) => String(part).padStart(2, "0")).join(":");
}

function calculate({ duration, playbackSpeed }: Arguments) {
  if (!/^(?:\d{1,6}:)?[0-5]?\d:[0-5]?\d$/.test(duration.trim())) return [];
  const [seconds, minutes, hours = 0] = duration.trim().split(":").reverse().map(Number);
  const speed = Number(playbackSpeed.trim().replace(/x$/i, ""));
  if (!Number.isFinite(speed) || speed <= 0) return [];

  const totalSeconds = hours * 3600 + minutes * 60 + seconds;
  const playbackSeconds = Math.round(totalSeconds / speed);
  const completionTime = new Date(Date.now() + playbackSeconds * 1000);
  if (!Number.isFinite(completionTime.getTime())) return [];

  return [
    ["New duration", convertSecondsToTime(playbackSeconds)],
    [speed >= 1 ? "Time saved" : "Extra time", convertSecondsToTime(Math.abs(totalSeconds - playbackSeconds))],
    ["Finish time", completionTime.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })],
  ];
}

export default function QuickCalculateDuration(props: { arguments: Arguments }) {
  const results = calculate(props.arguments);
  return (
    <List filtering={false}>
      <List.EmptyView title="Enter MM:SS or HH:MM:SS and a positive speed." description="For example: 01:30:00 and 1.5" />
      {results.map(([label, value]) => (
        <List.Item
          key={label}
          title={value}
          subtitle={label}
          actions={
            <ActionPanel>
              <Action.CopyToClipboard content={value} />
            </ActionPanel>
          }
        />
      ))}
    </List>
  );
}
