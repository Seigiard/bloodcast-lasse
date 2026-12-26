import {
  ActionPanel,
  List,
  Action,
  getPreferenceValues,
  Clipboard,
  showToast,
  Toast,
  Icon,
} from "@raycast/api";
import { useEffect, useState } from "react";

import { getHistory as fetchHistory, deleteHistoryEntry } from "./uuidHistory";
import { HistoryEntry } from "./uuidHistory";

export default function ViewHistory() {
  const [history, setHistory] = useState<HistoryEntry[]>([]);
  const { defaultAction } = getPreferenceValues<Preferences.ViewHistory>();

  useEffect(() => {
    async function loadHistory() {
      const historyData = await fetchHistory();
      const reversedHistoryData = historyData.reverse();
      setHistory(reversedHistoryData);
    }

    loadHistory();
  }, []);

  const deleteEntry = async (uuid: string) => {
    const updatedHistory = await deleteHistoryEntry(uuid);
    setHistory(updatedHistory); // Update the state with the history after deletion
  };

  const copyOrPasteAllUUIDs = async () => {
    const allUUIDs = history.map((entry) => entry.uuid).join("\r\n"); // Join all UUIDs with newline

    if (defaultAction === "copy") {
      await Clipboard.copy(allUUIDs);
      showToast(Toast.Style.Success, "Copied all UUIDs to clipboard.");
    } else if (defaultAction === "paste") {
      await Clipboard.paste(allUUIDs);
      showToast(Toast.Style.Success, "Pasted all UUIDs.");
    }
  };

  return (
    <List>
      {history.map((entry, index) => {
        const date = new Date(entry.timestamp);

        return (
          <List.Item
            key={index}
            title={entry.uuid}
            accessories={[
              { tag: entry.type, tooltip: "Type", icon: Icon.Tag },
              { date: date, tooltip: date.toLocaleString(), icon: Icon.Clock },
            ]}
            actions={
              <ActionPanel>
                <Action.CopyToClipboard content={entry.uuid} />
                <Action
                  // eslint-disable-next-line @raycast/prefer-title-case
                  title={`${defaultAction === "copy" ? "Copy" : "Paste"} All UUIDs`}
                  icon={Icon.Clipboard}
                  onAction={copyOrPasteAllUUIDs}
                />
                <ActionPanel.Section>
                  <Action
                    title="Delete Entry"
                    onAction={() => deleteEntry(entry.uuid)}
                    icon={Icon.Trash}
                    style={Action.Style.Destructive}
                    shortcut={{ modifiers: ["ctrl"], key: "x" }}
                  />
                </ActionPanel.Section>
              </ActionPanel>
            }
          />
        );
      })}
    </List>
  );
}
