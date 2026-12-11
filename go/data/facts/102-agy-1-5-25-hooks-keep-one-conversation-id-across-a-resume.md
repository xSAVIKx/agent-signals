# 102. agy 1.5.25 hooks keep one conversation ID across a resume

## Measured

2026-12-11 (UTC), agy 1.5.25, on Linux (Debian 13, x64, kernel 6.12).
The agy hook contract tests of the tg-bridge project measured it, not the
kit of this repository: `tests/contract/test_agy_hooks_contract.py`. The
conditions, the hooks file and the recorder are the same as in fact 101:
the fake model `agent-signals-fake-model` from the agent-signals tag
`go/v0.20.0`, a new agy home, a new work folder that was not in a temp
folder, and a private tmux server, tmux 3.5a. Measured on: real machine.

The test `test_the_conversation_flag` did these steps in one tmux pane:

1. It started agy and sent the prompt `Say hello. marker-<uuid>`.
2. It started agy again in the same pane with
   `tmux respawn-pane -k` and the option `--conversation <id>`, with the
   conversation ID of step 1. It sent a second prompt.
3. It started agy again in the same pane with
   `--conversation <zero-uuid>`, an ID that agy did not know. `<zero-uuid>`
   stands for the UUID with all digits 0. It sent a third prompt.

After each start, the test waited for an idle screen, read
`#{pane_dead}`, and saved the screen. After each turn, it waited 2 s and
copied the hook records.

## What was measured

1. In each of the 34 records of the 7 test runs of fact 101,
   `conversationId` and `rootConversationId` were equal. The value was a
   UUID of 36 characters in lowercase. `ANTIGRAVITY_CONVERSATION_ID` in
   the environment of the hook process had the same value. No run had a
   subagent.
2. All records of one conversation had the same ID: the first turn, the
   two invocations of a turn with a tool call, and the turn after the
   resume of step 2. Each test run gave a different ID.
3. After step 2, the screen read idle and `#{pane_dead}` was 0. The screen
   showed the prompt and the answer of the first turn above the box. Above
   the box it also showed this notice:

   ```
   ⚠ Conversation already open
     ⎿  When you opened this conversation it was already open in another CLI
        instance on this machine. Sending messages from both may cause conflicts.
        Use /fork to continue here separately.
   ```

   The screen is `agy/idle-conversation-resumed-linux-v1-5-25`.
4. The turn after the resume gave `PreInvocation`, `PostInvocation` and
   `Stop`, with no `SessionStart`. All three had the ID of step 1.
   `PreInvocation` had `initialNumSteps` 3 and `invocationNum` 0. The
   first turn had `initialNumSteps` 1. `lastUserInput` held the second
   prompt.
5. After step 3, the screen read idle and `#{pane_dead}` was 0. The first
   line of the screen was
   `warning: conversation "<zero-uuid>" not found`. Below it, agy drew a
   new start: the logo, the version, the model, the work folder and an
   empty box. The screen did
   not show the earlier turns. The screen is
   `agy/idle-conversation-not-found-linux-v1-5-25`.
6. The turn after step 3 gave `SessionStart`, `PreInvocation`,
   `PostInvocation` and `Stop`, about 4.4 s after the turn of step 2. The
   four records had a new ID. It was not the ID of step 1, and it was not
   the ID of step 3.

## Comparison with other facts

- Fact 28 (agy 1.4.7): the hook process had `ANTIGRAVITY_CONVERSATION_ID`
  in its environment. Item 1 adds that it is equal to `conversationId`.
  Fact 28 gave no `rootConversationId` key.
- Fact 43 (agy 1.4.7): `--conversation <id>` used the same conversation
  ID, `SessionStart` did not fire again, and the screen showed the earlier
  turns. Items 2 to 4 agree for agy 1.5.25.
- Fact 43 did not measure an unknown ID. Items 5 and 6 are new.
- Fact 43 did not report the notice of item 3. In fact 43, each start
  came after the earlier process had stopped. Here, `respawn-pane -k`
  stopped the earlier process and started the new one at once.

## Mechanism

agy names the brain folder of a conversation with its ID
(`artifactDirectoryPath` in fact 101). Fact 28 found the same ID in the
names of the `presence` and `conversations` files. agy 1.5.25 starts a new
conversation when `--conversation` names an ID that it does not know. It
does not stop.

Not known: why agy showed the notice of item 3. The presence file is a
`flock` lock (fact 44), and the kernel frees a lock when its process
stops. The test did not record whether the earlier process had stopped
when the new process started.

## Use

- A reader can take the conversation ID from `conversationId` of any
  hook, or from `ANTIGRAVITY_CONVERSATION_ID`. It must not wait for
  `SessionStart`: a resumed conversation sends none.
- A tool that starts agy with `--conversation <id>` must compare the ID of
  the next hook with `<id>`. A different ID means that agy did not find the
  conversation and started a new one. The screen also shows the warning
  line of item 5.

## Incident

None.

## Screens

| Screen | State | Item |
|---|---|---|
| `idle-conversation-resumed-linux-v1-5-25` | IDLE | 3 |
| `idle-conversation-not-found-linux-v1-5-25` | IDLE | 5 |

## Not measured

- A subagent. `rootConversationId` can differ from `conversationId` there.
- `--continue`, and `--conversation` with an ID of a conversation of
  another work folder or another home.
- The notice of item 3 when the earlier process stopped before the new
  start. The text of the screen after the turn of step 2.
- What `initialNumSteps` counts. The transcript was not read.
- A real model, a real home and a real login.
- More than one run of the conversation test in the records of this fact.
- macOS and Windows. The CPU model was not recorded. Other agy versions.
