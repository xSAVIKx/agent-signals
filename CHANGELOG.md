# Changelog

## [0.32.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.31.0...corpus-v0.32.0) (2026-12-23)


### Features

* **facts:** add facts 111 to 113 and kit screens of Codex CLI 0.175.0 and 0.178.0 ([#270](https://github.com/xSAVIKx/agent-signals/issues/270)) ([6072ca8](https://github.com/xSAVIKx/agent-signals/commit/6072ca8c26b7484af9d91db163abbc84fd64742c))
* **kit:** add the Claude Code steps for a shell dialog, unsent text and no spinner verbs ([#268](https://github.com/xSAVIKx/agent-signals/issues/268)) ([a419fbc](https://github.com/xSAVIKx/agent-signals/commit/a419fbc377c111f3bf369515147a21e4264bb8ef))
* **tools:** add a script that compares the corpus versions with the releases ([#281](https://github.com/xSAVIKx/agent-signals/issues/281)) ([b91729e](https://github.com/xSAVIKx/agent-signals/commit/b91729ecc39c5f8b3825b5e1360115b23e52c17b))
* **tools:** add one command for the checks before a commit ([#282](https://github.com/xSAVIKx/agent-signals/issues/282)) ([d97f043](https://github.com/xSAVIKx/agent-signals/commit/d97f0430a712c5a3ce428c2a3d5fc79390b3fa39))


### Bug Fixes

* **corpus:** record the account name replacement of older Codex CLI screens ([#255](https://github.com/xSAVIKx/agent-signals/issues/255)) ([f16f1b1](https://github.com/xSAVIKx/agent-signals/commit/f16f1b13ad982570b72c853068ec1770ef189a4a))
* **kit:** do not count a stale busy line as a busy agent ([#267](https://github.com/xSAVIKx/agent-signals/issues/267)) ([0a2f22e](https://github.com/xSAVIKx/agent-signals/commit/0a2f22e32484642637ce5988e39675b1e08d4fe4))
* **kit:** do not end the busy wait during a count of screen changes ([#294](https://github.com/xSAVIKx/agent-signals/issues/294)) ([4b24c04](https://github.com/xSAVIKx/agent-signals/commit/4b24c04b496195abf544d56e5839c205e8e9c208))
* **kit:** give a caution when a throwaway home can read the real settings ([#271](https://github.com/xSAVIKx/agent-signals/issues/271)) ([3c7f57c](https://github.com/xSAVIKx/agent-signals/commit/3c7f57c5e41499d62aacbccb5e3da825fd912fe2))
* **kit:** give a slow screen read 3 tries in the busy check ([#276](https://github.com/xSAVIKx/agent-signals/issues/276)) ([d062fff](https://github.com/xSAVIKx/agent-signals/commit/d062fffa6058f759814c4fd311838690e224dbee))
* **kit:** give the watch of a real session on Windows 60 s to end ([#286](https://github.com/xSAVIKx/agent-signals/issues/286)) ([4070ea8](https://github.com/xSAVIKx/agent-signals/commit/4070ea85d1e7f07e3247798863c95ab991f05f4c))
* **kit:** never report a start when the pane gave up at the recording gate ([#292](https://github.com/xSAVIKx/agent-signals/issues/292)) ([bec14be](https://github.com/xSAVIKx/agent-signals/commit/bec14be9e5734adf00563eaa40fd4d1da5117bb9))
* **kit:** refuse a cast that shows a root in parts split by control sequences ([#272](https://github.com/xSAVIKx/agent-signals/issues/272)) ([ab19228](https://github.com/xSAVIKx/agent-signals/commit/ab192289b357d5f4f441834deae57c31af1b3c7c))
* **kit:** use an exclusive lock file for kit trace ([#283](https://github.com/xSAVIKx/agent-signals/issues/283)) ([ffbba0e](https://github.com/xSAVIKx/agent-signals/commit/ffbba0e0262722a77b2baf439e1af7af7af4183d))
* remove the causes of four flaky tests ([#274](https://github.com/xSAVIKx/agent-signals/issues/274)) ([dc3c8c1](https://github.com/xSAVIKx/agent-signals/commit/dc3c8c10295a00c1e4221ed2ba06cb08a717612f))
* **scrub:** replace each of two private values that are next to each other ([#288](https://github.com/xSAVIKx/agent-signals/issues/288)) ([fe16a82](https://github.com/xSAVIKx/agent-signals/commit/fe16a82db1db424bf5ff4020f6efa71cca2c460e))
* **site:** give each page a description that a search engine can show ([#290](https://github.com/xSAVIKx/agent-signals/issues/290)) ([6fecd81](https://github.com/xSAVIKx/agent-signals/commit/6fecd818c0391dd7261a41a7d3b41549bbe5ac79))
* **tools:** copy the data without cp -R in the sync scripts ([#261](https://github.com/xSAVIKx/agent-signals/issues/261)) ([afc0121](https://github.com/xSAVIKx/agent-signals/commit/afc0121e6f0f9c5f5665d2b9bf94d0b15512ea0c))
* **tools:** take the home and the machine of a screen description from the run ([#273](https://github.com/xSAVIKx/agent-signals/issues/273)) ([a1fb5f7](https://github.com/xSAVIKx/agent-signals/commit/a1fb5f76543ad80191f8344b4dbe2465ba268ca8))
* **validate:** refuse macOS temp folder paths ([#256](https://github.com/xSAVIKx/agent-signals/issues/256)) ([8b584a5](https://github.com/xSAVIKx/agent-signals/commit/8b584a56a88b6aa41d166f62742070b456d52d36))


### Performance Improvements

* **scrub:** keep the time linear for long indented text ([#289](https://github.com/xSAVIKx/agent-signals/issues/289)) ([916cbe3](https://github.com/xSAVIKx/agent-signals/commit/916cbe31bfb707bf4e06f6a72df4e44566eefb44))

## [0.31.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.30.0...corpus-v0.31.0) (2026-12-17)


### Features

* **corpus:** add kit screens of agy 1.5.30, Claude Code 2.1.346, Codex CLI 0.172.0 and 0.177.4, Cursor CLI 2026.12.10 and Gemini CLI 0.73.0 ([#251](https://github.com/xSAVIKx/agent-signals/issues/251)) ([da82150](https://github.com/xSAVIKx/agent-signals/commit/da82150a06c6c78065442c1cd1a1de04fdff800f))
* **fixtures:** add the usage-limit/1 fixtures of Claude Code, Codex CLI and agy ([#253](https://github.com/xSAVIKx/agent-signals/issues/253)) ([f901fb9](https://github.com/xSAVIKx/agent-signals/commit/f901fb96727363a2a57cf3e93b0512242e9ee1ac))

## [0.30.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.29.0...corpus-v0.30.0) (2026-12-12)


### Features

* **fixtures:** add the handoff-note/1 fixtures of the shared spec ([#248](https://github.com/xSAVIKx/agent-signals/issues/248)) ([4b86eb5](https://github.com/xSAVIKx/agent-signals/commit/4b86eb581c5d78f15b68b4b7b4eedbb3d4efb993))

## [0.29.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.28.2...corpus-v0.29.0) (2026-12-12)


### Features

* **corpus:** add agy 1.5.25 screens and permission facts from the tg-bridge contract tests ([#244](https://github.com/xSAVIKx/agent-signals/issues/244)) ([f338f24](https://github.com/xSAVIKx/agent-signals/commit/f338f2442ef07c0aadec797e91ab2908190b71a6))
* **corpus:** add the agy 1.5.25 hook facts from the tg-bridge contract tests ([#245](https://github.com/xSAVIKx/agent-signals/issues/245)) ([e91eb86](https://github.com/xSAVIKx/agent-signals/commit/e91eb868b6c7f7cc5c70dd4f9b976e4830b4a2b7))
* **fake-model:** add the trigger "Fail with 429" for a usage limit ([#242](https://github.com/xSAVIKx/agent-signals/issues/242)) ([8b1ea54](https://github.com/xSAVIKx/agent-signals/commit/8b1ea549445fbed611c2411c115785be78e16943))

## [0.28.2](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.28.1...corpus-v0.28.2) (2026-12-04)


### Bug Fixes

* give the ConPTY screen an alternate screen, as in tmux ([#235](https://github.com/xSAVIKx/agent-signals/issues/235)) ([e1cee9a](https://github.com/xSAVIKx/agent-signals/commit/e1cee9ae41a17117791b0c11817fc954d816c890))
* **kit:** see a process of root as live in kit_pid_live ([#237](https://github.com/xSAVIKx/agent-signals/issues/237)) ([a1d7972](https://github.com/xSAVIKx/agent-signals/commit/a1d7972f0de237d3a4aafeb9df4cb6719ac7c777))

## [0.28.1](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.28.0...corpus-v0.28.1) (2026-11-22)


### Bug Fixes

* **kit:** exit 0 on a skip of the plan on Windows ([#232](https://github.com/xSAVIKx/agent-signals/issues/232)) ([19ea17a](https://github.com/xSAVIKx/agent-signals/commit/19ea17afbe05d117b0e01afa64360b5bad5f3c4c))
* **kit:** keep one summary line for each step file ([#231](https://github.com/xSAVIKx/agent-signals/issues/231)) ([917b9e7](https://github.com/xSAVIKx/agent-signals/commit/917b9e75dddbeeea108e35809324249767d2e282))
* **kit:** list the kit edit lines in summary.txt on Linux and macOS ([#234](https://github.com/xSAVIKx/agent-signals/issues/234)) ([55054cf](https://github.com/xSAVIKx/agent-signals/commit/55054cf95592fed1a96a99b12b90988b1acd4ce0))

## [0.28.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.27.0...corpus-v0.28.0) (2026-11-22)


### Features

* **corpus:** add kit fixture screens of Claude Code 2.1.327, Codex CLI 0.170.0, agy 1.5.11 and Cursor CLI 2026.11.17 ([#222](https://github.com/xSAVIKx/agent-signals/issues/222)) ([80805e3](https://github.com/xSAVIKx/agent-signals/commit/80805e3c6bd8081b48354ab3044edcba95371448))
* **corpus:** add kit screens of Claude Code 2.1.330, Codex CLI 0.171.0, agy 1.5.14, Cursor CLI 2026.11.19 and Gemini CLI 0.70.0 ([#228](https://github.com/xSAVIKx/agent-signals/issues/228)) ([3355177](https://github.com/xSAVIKx/agent-signals/commit/3355177dace5a0e3d7835c1f7c5c025cdec8701f))
* **kit:** add a pre-run checklist and kit start --skip-agent ([#229](https://github.com/xSAVIKx/agent-signals/issues/229)) ([d737879](https://github.com/xSAVIKx/agent-signals/commit/d737879e8a72a8e33f2ea1929daebb7bae021d40))
* **site:** add a page with the states of each agent ([#217](https://github.com/xSAVIKx/agent-signals/issues/217)) ([6f045ef](https://github.com/xSAVIKx/agent-signals/commit/6f045efaa6aa26318aedcec0337e01c69f829d2f))
* **site:** add facet filters to the corpus page ([#216](https://github.com/xSAVIKx/agent-signals/issues/216)) ([ae278f7](https://github.com/xSAVIKx/agent-signals/commit/ae278f7fcfa94740b2f84ab86870b3105d854e8b))
* **site:** add JSON-LD structured data to each page ([#210](https://github.com/xSAVIKx/agent-signals/issues/210)) ([5d791b1](https://github.com/xSAVIKx/agent-signals/commit/5d791b10e714b6cd98677d2e33ecc3bff185949a))


### Bug Fixes

* **scenarios:** skip a file that is gone in snapshot_files ([#227](https://github.com/xSAVIKx/agent-signals/issues/227)) ([387e0bd](https://github.com/xSAVIKx/agent-signals/commit/387e0bd407aad55fa7f12c31fae7eada384bf24b))
* **site:** use the identity page background for theme-color ([#226](https://github.com/xSAVIKx/agent-signals/issues/226)) ([f062fb6](https://github.com/xSAVIKx/agent-signals/commit/f062fb61a97a262087af9fcc7481aa4ae47eeb64))

## [0.27.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.26.0...corpus-v0.27.0) (2026-11-21)


### Features

* **release:** attach corpus archives, SHA256SUMS and an attestation to each corpus release ([#215](https://github.com/xSAVIKx/agent-signals/issues/215)) ([2621cb8](https://github.com/xSAVIKx/agent-signals/commit/2621cb8822283b227e93c02dc8b1ed01ba1fbc5a))
* **site:** show the corpus version in the footer and the JSON indexes ([#214](https://github.com/xSAVIKx/agent-signals/issues/214)) ([df8b150](https://github.com/xSAVIKx/agent-signals/commit/df8b1508507bbedd27b5aacccd11443d635fa636))
* **site:** use identity 1.2.0 and the More projects back link ([#223](https://github.com/xSAVIKx/agent-signals/issues/223)) ([62f497b](https://github.com/xSAVIKx/agent-signals/commit/62f497bd694356df9b16a361539dc6a15fae208c))
* **site:** use the shared identity for neutrals and fonts ([3db1afe](https://github.com/xSAVIKx/agent-signals/commit/3db1afef4247f04c3e6423f3a34265e71c090229))
* **site:** use the shared identity for neutrals and fonts ([0da2186](https://github.com/xSAVIKx/agent-signals/commit/0da2186c2db05a51ed2914679a870c059abd1a55))


### Bug Fixes

* **kit:** read the epoch ms from date +%s.%N, not %3N ([#218](https://github.com/xSAVIKx/agent-signals/issues/218)) ([43c0c24](https://github.com/xSAVIKx/agent-signals/commit/43c0c24bd3f44059067d06acc32ad4ccb474ff78))

## [0.26.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.25.3...corpus-v0.26.0) (2026-11-18)


### Features

* **corpus:** add screens from kit runs on laptops ([7aba972](https://github.com/xSAVIKx/agent-signals/commit/7aba9721f18ba3121d77b6c53cad630ebbd3ab95))
* **corpus:** add screens from kit runs on laptops ([f3a8db8](https://github.com/xSAVIKx/agent-signals/commit/f3a8db85623bf9034d244518f283fa9f4dc2d4ce))


### Bug Fixes

* **kit:** join each wrap of a macOS temp folder ID ([3bf1161](https://github.com/xSAVIKx/agent-signals/commit/3bf116183321a8c281e7bf13f21629859a8170da))
* **kit:** join the wrapped tail of a macOS temp folder ID ([aa0d05f](https://github.com/xSAVIKx/agent-signals/commit/aa0d05fc1baaf21b096bf62b76b937787140041a))
* **kit:** keep the old login error matches and test each screen line in the importer ([545893b](https://github.com/xSAVIKx/agent-signals/commit/545893b28eef684a9768438f27e0d18c4a1f682c))
* **kit:** match a login error only at the line start ([1662acd](https://github.com/xSAVIKx/agent-signals/commit/1662acdf199d968d873a65a6a68fde16b1205d73))
* **kit:** match a login error only at the start of an error line ([92372c0](https://github.com/xSAVIKx/agent-signals/commit/92372c07403ffe5bd666e0174a122876b815a822))
* **kit:** match an extra root in a macOS temp folder after an earlier scrub ([b081c97](https://github.com/xSAVIKx/agent-signals/commit/b081c977fbb18df6c69e6ab65f6c53d89cb852a9))
* **kit:** match the Claude Code mode lines on the idle screen ([e8c335e](https://github.com/xSAVIKx/agent-signals/commit/e8c335e8835a6ec423b1165853563ffd0b7f731b))
* **kit:** match the Claude Code mode lines on the idle screen ([91e0b79](https://github.com/xSAVIKx/agent-signals/commit/91e0b797c24cc26fc601cd081c5a7afff33c2315))
* **kit:** read "Authentication error" as an agent error ([70dc797](https://github.com/xSAVIKx/agent-signals/commit/70dc7972c46f5cd90bbea35ba097dfef0eb3911a))
* **kit:** read "Authentication error" as an agent error ([87d9c46](https://github.com/xSAVIKx/agent-signals/commit/87d9c46c64e41ad8be5da27da8ade9ea13a4d3cf))
* **kit:** read the fake model log of a Windows step with shared access ([d4503cc](https://github.com/xSAVIKx/agent-signals/commit/d4503ccc4c08abaaccab137ff6603d822eb62473))
* **kit:** read the fake model log of a Windows step with shared access ([ccbc575](https://github.com/xSAVIKx/agent-signals/commit/ccbc575bea8e8d11fd4014cfbd15c041954361ee))
* **kit:** report a failed read of the fake model log ([3aef919](https://github.com/xSAVIKx/agent-signals/commit/3aef919c74ba077ecf32b024c645ca93901043d5))
* **kit:** restore the stream of Read-Shared in the Windows step ([1fe7642](https://github.com/xSAVIKx/agent-signals/commit/1fe76420ac59627b51948f49eb1bfe0fd4fc6626))
* **kit:** scrub a macOS temp folder ID at a path end and in a wrap ([f9e3f95](https://github.com/xSAVIKx/agent-signals/commit/f9e3f95eef5418603a1dd8276f0d4c43ff401905))
* **kit:** scrub plan names and the macOS temp folder ID ([d3c80e0](https://github.com/xSAVIKx/agent-signals/commit/d3c80e07c600df14e921ee837ba24874dc5da55a))
* **kit:** scrub plan names and the macOS temp folder ID ([ced2e6b](https://github.com/xSAVIKx/agent-signals/commit/ced2e6b3a0787c0ccaac4387e170de478c61f979))

## [0.25.3](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.25.2...corpus-v0.25.3) (2026-11-16)


### Bug Fixes

* **kit:** see the Cursor CLI idle after its trust dialog ([c1ae120](https://github.com/xSAVIKx/agent-signals/commit/c1ae120d5d6d5eb14ce39d4d20335ea01daecb0a))
* **kit:** see the Cursor CLI idle after its trust dialog ([b9febb0](https://github.com/xSAVIKx/agent-signals/commit/b9febb08855472a4d6ed0dc06134c82ca1c90365))

## [0.25.2](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.25.1...corpus-v0.25.2) (2026-11-15)


### Bug Fixes

* **kit:** add a Windows probe of Gemini CLI, so that the guided watch knows the agent ([7683270](https://github.com/xSAVIKx/agent-signals/commit/7683270ad40556799b9416e10af66192d85f0192))
* **kit:** add a Windows probe of Gemini CLI, so that the guided watch knows the agent ([5e9b998](https://github.com/xSAVIKx/agent-signals/commit/5e9b998c55655af0266594526849df9e4b142e26))
* **kit:** do not see the Cursor CLI idle under its trust dialog ([b9dc6aa](https://github.com/xSAVIKx/agent-signals/commit/b9dc6aa41a537f6985ed4e12555cae916f7c4cd5))
* **kit:** do not see the Cursor CLI idle under its trust dialog ([abf40af](https://github.com/xSAVIKx/agent-signals/commit/abf40afb9e12b64e61c3967ebeffaa8e0117c382))
* **kit:** fail a session step with agent-error when a screen shows an agent error ([4409a8b](https://github.com/xSAVIKx/agent-signals/commit/4409a8b8947ae6aea5b258038b5362beb03a4f3c))
* **kit:** fail a session step with agent-error when a screen shows an agent error ([a08036d](https://github.com/xSAVIKx/agent-signals/commit/a08036d2d73fe6db263145c54534b9155cf15e9c))
* **kit:** keep clock-gap over agent-error as the final reason ([34529d1](https://github.com/xSAVIKx/agent-signals/commit/34529d10c23f4326ba05de483de3a8c436988327))
* **kit:** read GEMINI_CLI_HOME and hide the project folder in the Gemini Windows probe ([07072d9](https://github.com/xSAVIKx/agent-signals/commit/07072d9d3bbb96ef4e6c842f8d241c212be2a157))
* **kit:** retry the ready file of the ConPTY driver when Windows holds it ([82f4be0](https://github.com/xSAVIKx/agent-signals/commit/82f4be00281513f3d54ec590901fc579f8c2a907))
* **kit:** retry the ready file of the ConPTY driver when Windows holds it ([b0e0c10](https://github.com/xSAVIKx/agent-signals/commit/b0e0c10e8ca83ded3898eff107a0e376e41aff64))
* **kit:** wait 0.5 s after the hang-up time before the stop of the session pids ([69ecece](https://github.com/xSAVIKx/agent-signals/commit/69ecece951dca5f0b712e6bebdb78cee8bbb0309))
* **kit:** wait 0.5 s after the hang-up time before the stop of the session pids ([b57b3c6](https://github.com/xSAVIKx/agent-signals/commit/b57b3c67a2320ac01af14b4d3130d22a947e3fe2))
* run the kit the same way in ksh93, mksh and yash, and test 7 shells in CI ([c4018cb](https://github.com/xSAVIKx/agent-signals/commit/c4018cb2f369b0ec56a16210d28037f55c3621ab))

## [0.25.1](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.25.0...corpus-v0.25.1) (2026-11-15)


### Bug Fixes

* **scrub:** replace a path that an agent shortened with /…/ ([#183](https://github.com/xSAVIKx/agent-signals/issues/183)) ([c78de03](https://github.com/xSAVIKx/agent-signals/commit/c78de03ac48cd76670665bb39273c540cbc7b3f2))

## [0.25.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.24.0...corpus-v0.25.0) (2026-11-15)


### Features

* **corpus:** add the idle, busy and permission screens of Claude Code 2.1.325, Codex 0.169.0 and agy 1.5.8 ([da9719b](https://github.com/xSAVIKx/agent-signals/commit/da9719b6279f1d8c949b5c7b1ae02385098942c3))
* **corpus:** add the screens of Claude Code 2.1.325, Codex 0.169.0 and agy 1.5.8 ([16b54fa](https://github.com/xSAVIKx/agent-signals/commit/16b54fa4a63db3f40be7eadc9890c4971e817a76))


### Bug Fixes

* keep the step marker while a timed-out step script runs ([3900850](https://github.com/xSAVIKx/agent-signals/commit/3900850382e7f2af336043a8f3685fb54c18683c))
* **kit:** do not stop the guided watch with the daemons of a throwaway home ([2a1878b](https://github.com/xSAVIKx/agent-signals/commit/2a1878b5d4903fd49bd0fbe5c533ff9e635bcd07))
* **kit:** end a Windows step script and its session when kit step is killed ([0349eb4](https://github.com/xSAVIKx/agent-signals/commit/0349eb42533485dac8e53d766d2d3bfc3fab5d05))
* **kit:** finish a step and stop its session when kit step gets a signal or a kill ([68166d8](https://github.com/xSAVIKx/agent-signals/commit/68166d88229b3abb3cbef5b6bf63e80508da821b))
* **kit:** finish a step and stop its session when kit step gets a signal or a kill ([3433165](https://github.com/xSAVIKx/agent-signals/commit/34331654d6d69e2c192ffdb6284c7e2370bd7672))
* **kit:** give the end of the watch 20 s also with short test waits ([5b05dd5](https://github.com/xSAVIKx/agent-signals/commit/5b05dd5b5d2be1169bcec6e2de5da64773de0d94))
* **kit:** run the conpty session steps with a uv Python on Windows ([4cc3d13](https://github.com/xSAVIKx/agent-signals/commit/4cc3d13de2aad4d2caddda2f4a78281acb3e0026))
* **kit:** see a busy turn from screen changes when the agent draws no busy line ([28708e4](https://github.com/xSAVIKx/agent-signals/commit/28708e4856bb5882279095f4dc493bf36c5b6a01))
* **kit:** see busy turns with no busy line, and run conpty steps with a uv Python ([9f24e87](https://github.com/xSAVIKx/agent-signals/commit/9f24e87f4c9f13bf5ab17aa37bbe39f53fad5827))
* **kit:** see the write dialog of the Cursor CLI ([0d68aa1](https://github.com/xSAVIKx/agent-signals/commit/0d68aa10aa0719c03d35eb9c40a77b9cea86c3eb))
* read the uv Python path in UTF-8 and wait for the stub timer ([0ce44b0](https://github.com/xSAVIKx/agent-signals/commit/0ce44b00cacf0d9fed9e7068db8089ff1dd2d824))
* **test:** count the fixture steps, a lost record and a bad regex in kit-repeat.sh ([5079c65](https://github.com/xSAVIKx/agent-signals/commit/5079c653ddce40bbdcbb207674fa1abaab1d9c4f))

## [0.24.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.23.0...corpus-v0.24.0) (2026-11-14)


### Features

* **kit:** run Gemini CLI with the fake model and measure when it asks ([7ec5bd5](https://github.com/xSAVIKx/agent-signals/commit/7ec5bd50ebad1a0402081ad30b813b1be3b0072c))
* **kit:** run Gemini CLI with the fake model and measure when it asks ([eb3d8fc](https://github.com/xSAVIKx/agent-signals/commit/eb3d8fc22d4717d0cae2ce12df10b34451370ce2))


### Bug Fixes

* **kit:** accept the upper-case schema types of responseSchema in the fake model ([1bc433d](https://github.com/xSAVIKx/agent-signals/commit/1bc433d8762fde601fcbfc8620d6ec94fa64b100))

## [0.23.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.22.0...corpus-v0.23.0) (2026-11-14)


### Features

* **ci:** keep one issue for each traced agent version ([#168](https://github.com/xSAVIKx/agent-signals/issues/168)) ([b461062](https://github.com/xSAVIKx/agent-signals/commit/b461062a1e68f3fb4bafa6de72be056ff4165809))
* **ci:** run the traces with eBPF on the Linux runners ([#157](https://github.com/xSAVIKx/agent-signals/issues/157)) ([4f4887c](https://github.com/xSAVIKx/agent-signals/commit/4f4887c1a747c837eba0cafca2f9e611874f528b))
* **kit:** add the ebpf check to kit trace ([#152](https://github.com/xSAVIKx/agent-signals/issues/152)) ([86f581a](https://github.com/xSAVIKx/agent-signals/commit/86f581a4f53fdedee7a4ee8393a5ce17ec708f64))
* **site:** add social metadata, a 404 page and a hub link ([#147](https://github.com/xSAVIKx/agent-signals/issues/147)) ([f5eb72b](https://github.com/xSAVIKx/agent-signals/commit/f5eb72be4b5c6827158ce8d80623c398d1b96257))
* **site:** give the site its own icon ([#161](https://github.com/xSAVIKx/agent-signals/issues/161)) ([6d018b3](https://github.com/xSAVIKx/agent-signals/commit/6d018b3a34d1d0307919c2d6df6e76f4229351b4))


### Bug Fixes

* **kit:** check the owner of the trace folder with POSIX find ([#162](https://github.com/xSAVIKx/agent-signals/issues/162)) ([25259da](https://github.com/xSAVIKx/agent-signals/commit/25259da378c6076b616811f2b182bc8a5711128f))
* **kit:** run one step at a time in a run ([cd1c1f6](https://github.com/xSAVIKx/agent-signals/commit/cd1c1f659ef68f6d50c494e570d163413256d43b))
* **kit:** run one step at a time in a run ([ce3c023](https://github.com/xSAVIKx/agent-signals/commit/ce3c023678d484267e6c321898122156a33dc48c))
* **kit:** see a streamed Codex answer as busy in the interrupt step ([#163](https://github.com/xSAVIKx/agent-signals/issues/163)) ([c4e70c9](https://github.com/xSAVIKx/agent-signals/commit/c4e70c99cb99e8495ab53d79a0c2e90299a18f9f))
* **site:** stop publishing a robots.txt under the project path ([#156](https://github.com/xSAVIKx/agent-signals/issues/156)) ([b7bfd66](https://github.com/xSAVIKx/agent-signals/commit/b7bfd668cb14d8213b3e289cca793fd7e37c3cc6))
* **validate:** count session_ followed by a word as no session address ([#166](https://github.com/xSAVIKx/agent-signals/issues/166)) ([817dfd9](https://github.com/xSAVIKx/agent-signals/commit/817dfd90844f070129439df7518d0734678d78ad))

## [0.22.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.21.0...corpus-v0.22.0) (2026-11-12)


### Features

* **ci:** add the script that plans one issue for each traced agent version ([#155](https://github.com/xSAVIKx/agent-signals/issues/155)) ([867de10](https://github.com/xSAVIKx/agent-signals/commit/867de10a31feb5eb1fdee29216cd14052cb8b330))
* **kit:** build the eBPF events of a trace ([#151](https://github.com/xSAVIKx/agent-signals/issues/151)) ([fb19248](https://github.com/xSAVIKx/agent-signals/commit/fb19248d2d1bc10c86410ae8535d995f188fb857))
* **schema:** add the eBPF events and summary keys to the trace format ([#150](https://github.com/xSAVIKx/agent-signals/issues/150)) ([0269e6a](https://github.com/xSAVIKx/agent-signals/commit/0269e6a3eec78e2475d9c2b1a455e02f1c7fce2a))


### Bug Fixes

* fix three flaky tests of the Probes workflow ([#158](https://github.com/xSAVIKx/agent-signals/issues/158)) ([2b7337a](https://github.com/xSAVIKx/agent-signals/commit/2b7337a3e2d63d9f3aef64ceb7088507de5029ca))
* **kit:** check the clock gap and a busy agent in the Windows session steps ([#145](https://github.com/xSAVIKx/agent-signals/issues/145)) ([cc0bba8](https://github.com/xSAVIKx/agent-signals/commit/cc0bba8b64157b437bca3be4d9fffa67fde941ba))
* **kit:** fix the deferred findings of kit trace ([#148](https://github.com/xSAVIKx/agent-signals/issues/148)) ([76f3852](https://github.com/xSAVIKx/agent-signals/commit/76f3852afe0ad76120d191350c08731b24c9327a))
* **kit:** look for the busy line from the send in the interrupt step ([#159](https://github.com/xSAVIKx/agent-signals/issues/159)) ([abfcb13](https://github.com/xSAVIKx/agent-signals/commit/abfcb13c8bb003d624f4af8b21d1f79724daab40))
* **kit:** make the Windows busy-at-end test deterministic ([#153](https://github.com/xSAVIKx/agent-signals/issues/153)) ([d77bba2](https://github.com/xSAVIKx/agent-signals/commit/d77bba262f43292540d0e0752f645b69037140f4))

## [0.21.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.20.0...corpus-v0.21.0) (2026-11-11)


### Features

* **kit:** add a recording proxy for traced sessions ([#133](https://github.com/xSAVIKx/agent-signals/issues/133)) ([c6f7aa5](https://github.com/xSAVIKx/agent-signals/commit/c6f7aa57cf97fc7585441c7e12f8c00fb54215db))
* **kit:** add kit trace for terminal, network and file traces ([#141](https://github.com/xSAVIKx/agent-signals/issues/141)) ([77d9993](https://github.com/xSAVIKx/agent-signals/commit/77d9993056dbdc81c72a952357c54faa3150c03f))
* **kit:** build trace.json from the raw trace files ([#138](https://github.com/xSAVIKx/agent-signals/issues/138)) ([a924292](https://github.com/xSAVIKx/agent-signals/commit/a924292f3d43177836684ac3ac3d834d054fe31c))
* **kit:** record the states of a step on one clock for traces ([#130](https://github.com/xSAVIKx/agent-signals/issues/130)) ([7f79061](https://github.com/xSAVIKx/agent-signals/commit/7f7906107967adcfbb50842106719c57c6bc6cd6))
* **kit:** record the terminal of a traced session as asciicast ([#132](https://github.com/xSAVIKx/agent-signals/issues/132)) ([9fe73c0](https://github.com/xSAVIKx/agent-signals/commit/9fe73c0caa63aad725efd4e25705ea247d053a53))
* **kit:** watch the files of a traced session with inotify ([#134](https://github.com/xSAVIKx/agent-signals/issues/134)) ([15a03fe](https://github.com/xSAVIKx/agent-signals/commit/15a03fe3ea970cf311d73b8e364b2eace9200513))
* **schema:** add the trace format and validate traces/ ([#128](https://github.com/xSAVIKx/agent-signals/issues/128)) ([4b97bb7](https://github.com/xSAVIKx/agent-signals/commit/4b97bb78a2898c979ec104928ace6b8832f7bf46))


### Bug Fixes

* **kit:** count the Claude plan approval dialog in write-claude-plan ([#139](https://github.com/xSAVIKx/agent-signals/issues/139)) ([8c28622](https://github.com/xSAVIKx/agent-signals/commit/8c286226d9e0367b76f573e9e507366524d213fe))
* **kit:** delete the session socket folder, not the Codex daemon folder ([#142](https://github.com/xSAVIKx/agent-signals/issues/142)) ([9758b72](https://github.com/xSAVIKx/agent-signals/commit/9758b7220860e8bb53fb48da152bcd42f03cd7eb))
* **kit:** detect a sleeping machine and a busy agent in a session step ([#136](https://github.com/xSAVIKx/agent-signals/issues/136)) ([d406f3e](https://github.com/xSAVIKx/agent-signals/commit/d406f3ef17c20301cb4e5b286e6cee4dcc205c73))
* **kit:** make kit trace safe on a real machine ([#143](https://github.com/xSAVIKx/agent-signals/issues/143)) ([3fef0c5](https://github.com/xSAVIKx/agent-signals/commit/3fef0c5e2c35f3759d8dd13d5d0822790fcef0de))
* **kit:** pin the permission mode of the Claude and Codex permission steps ([#140](https://github.com/xSAVIKx/agent-signals/issues/140)) ([0db0d62](https://github.com/xSAVIKx/agent-signals/commit/0db0d62d68fcac4b098be5cb3bc9dc7d9acf7981))
* **kit:** scrub a path that wraps across screen lines ([#135](https://github.com/xSAVIKx/agent-signals/issues/135)) ([4fc44f7](https://github.com/xSAVIKx/agent-signals/commit/4fc44f700da99a4a4694cf87aa02ebe15f505bd9))

## [0.20.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.19.0...corpus-v0.20.0) (2026-11-09)


### Features

* **scenarios:** measure Claude Code after its pipes close and the Codex app-server status ([#124](https://github.com/xSAVIKx/agent-signals/issues/124)) ([6e89c43](https://github.com/xSAVIKx/agent-signals/commit/6e89c435e77fab45b707b72cd1abeecc93fca625))

## [0.19.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.18.2...corpus-v0.19.0) (2026-11-08)


### Features

* **probes:** run opencode with the fake model and measure when it asks ([#122](https://github.com/xSAVIKx/agent-signals/issues/122)) ([73d90da](https://github.com/xSAVIKx/agent-signals/commit/73d90da4664e4cfd2e3a8af46e288bcd34d8f6f7))

## [0.18.2](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.18.1...corpus-v0.18.2) (2026-11-08)


### Bug Fixes

* **probes:** keep work folders out of temp folders and pass JSON args on Windows ([#120](https://github.com/xSAVIKx/agent-signals/issues/120)) ([99450ef](https://github.com/xSAVIKx/agent-signals/commit/99450ef3a5815c3eead82d560005889c2793f6b5))

## [0.18.1](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.18.0...corpus-v0.18.1) (2026-11-08)


### Bug Fixes

* **corpus:** measure fact 085 with the run folder outside the temp folders ([#118](https://github.com/xSAVIKx/agent-signals/issues/118)) ([6e219ac](https://github.com/xSAVIKx/agent-signals/commit/6e219ac7648e74a9419256c02ce5e791c00eb053))

## [0.18.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.17.0...corpus-v0.18.0) (2026-11-08)


### ⚠ BREAKING CHANGES

* **python:** the package no longer installs on Python 3.10.

### Features

* **go:** answer the review requests of the auto modes in the fake model ([#114](https://github.com/xSAVIKx/agent-signals/issues/114)) ([ba051da](https://github.com/xSAVIKx/agent-signals/commit/ba051dac57c98f6c2fd1e80bcf4f9456af0321a3))
* **probes:** record the conditions of each session step and add one step for each mode ([#116](https://github.com/xSAVIKx/agent-signals/issues/116)) ([616d5de](https://github.com/xSAVIKx/agent-signals/commit/616d5de14e0bd72c7a324849838cd2a98585da1e))


### Build System

* **python:** require Python 3.11 or later ([#117](https://github.com/xSAVIKx/agent-signals/issues/117)) ([78ec4a8](https://github.com/xSAVIKx/agent-signals/commit/78ec4a88c9312c9dc2095b2e0e9bd8cdb9f98739))

## [0.17.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.16.1...corpus-v0.17.0) (2026-11-08)


### Features

* **go:** add the file-write texts "Write a file" and "Write outside" to the fake model ([#112](https://github.com/xSAVIKx/agent-signals/issues/112)) ([70c2cbe](https://github.com/xSAVIKx/agent-signals/commit/70c2cbe9de9510ae6eee8fd077a5c9875c14dc27))

## [0.16.1](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.16.0...corpus-v0.16.1) (2026-11-07)


### Bug Fixes

* **probes:** fixes from the unattended runs of 0.16.0 ([#110](https://github.com/xSAVIKx/agent-signals/issues/110)) ([c3758dc](https://github.com/xSAVIKx/agent-signals/commit/c3758dce81679765ce35475634b93cb7efeba014))

## [0.16.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.15.0...corpus-v0.16.0) (2026-11-07)


### Features

* **go:** add the fakemodel package and the agent-signals-fake-model command ([#106](https://github.com/xSAVIKx/agent-signals/issues/106)) ([ff12c2f](https://github.com/xSAVIKx/agent-signals/commit/ff12c2f6beee09c28d1fbd15eb06dd6b8fe08056))


### Bug Fixes

* **probes:** name the Cursor CLI cursor-agent in the kit ([#107](https://github.com/xSAVIKx/agent-signals/issues/107)) ([1e3a28e](https://github.com/xSAVIKx/agent-signals/commit/1e3a28e4ce49cf9bcf0531822dc8e074e2f8cea1))
* **probes:** stop the daemons of a test home and fail a test that leaves a process ([#108](https://github.com/xSAVIKx/agent-signals/issues/108)) ([2cae610](https://github.com/xSAVIKx/agent-signals/commit/2cae610c28788028cb92730bf5bb88ffffdad0dc))

## [0.15.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.14.1...corpus-v0.15.0) (2026-11-07)


### Features

* **probes:** add an unattended run and the agent prompt on the home page ([#104](https://github.com/xSAVIKx/agent-signals/issues/104)) ([e134d09](https://github.com/xSAVIKx/agent-signals/commit/e134d09bd7e6b3a89bbbdf5a84bbac28861ea1d2))


### Bug Fixes

* **probes:** add the broken-link change to the layout helper ([#103](https://github.com/xSAVIKx/agent-signals/issues/103)) ([e66f6db](https://github.com/xSAVIKx/agent-signals/commit/e66f6dbd0585515d36dc3bcac55564ba7d8319ad))

## [0.14.1](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.14.0...corpus-v0.14.1) (2026-11-07)


### Bug Fixes

* **probes:** report a broken link in the layout instead of a shell error ([#102](https://github.com/xSAVIKx/agent-signals/issues/102)) ([e0b1671](https://github.com/xSAVIKx/agent-signals/commit/e0b1671056874a4782e607a6f2976dad90cae3d6))

## [0.14.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.13.0...corpus-v0.14.0) (2026-11-07)


### Features

* **probes:** run the Claude Code, agy and Cursor login steps on the fake model ([#98](https://github.com/xSAVIKx/agent-signals/issues/98)) ([836988e](https://github.com/xSAVIKx/agent-signals/commit/836988e1034051808ba2b06608627f8b9537c1cd))

## [0.13.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.12.1...corpus-v0.13.0) (2026-11-07)


### Features

* **probes:** add the fixture home mode with a fake model for Codex ([#96](https://github.com/xSAVIKx/agent-signals/issues/96)) ([72b89ae](https://github.com/xSAVIKx/agent-signals/commit/72b89aeca4c11109edf5accdd9864ea398c9be75))

## [0.12.1](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.12.0...corpus-v0.12.1) (2026-11-07)


### Bug Fixes

* **probes:** use the newer run pointer ([#94](https://github.com/xSAVIKx/agent-signals/issues/94)) ([6f4b8dc](https://github.com/xSAVIKx/agent-signals/commit/6f4b8dc23e872b7a1bfe50a6c26a6d3174543d8b))

## [0.12.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.11.0...corpus-v0.12.0) (2026-11-07)


### Features

* add the agent prompt and the task file for the agent kit ([#87](https://github.com/xSAVIKx/agent-signals/issues/87)) ([481b2b9](https://github.com/xSAVIKx/agent-signals/commit/481b2b9b5edbee893fcdf0f6850975839d7e57cd))
* **facts:** measure early keys and the fast clear on Claude Code 2.1.316 and 2.1.318 ([#90](https://github.com/xSAVIKx/agent-signals/issues/90)) ([c7a4301](https://github.com/xSAVIKx/agent-signals/commit/c7a4301930f0fbdb4caed377ca0c1c130d3b84c8))
* **probes:** add kit doctor ([#77](https://github.com/xSAVIKx/agent-signals/issues/77)) ([b6dc86c](https://github.com/xSAVIKx/agent-signals/commit/b6dc86c19fd6b0775563f12862d391dc420063ba))
* **probes:** add kit session on tmux and a plain pty ([#83](https://github.com/xSAVIKx/agent-signals/issues/83)) ([af03596](https://github.com/xSAVIKx/agent-signals/commit/af03596bfc9698eba32d4adf59175718067d707b))
* **probes:** add test sessions on ConPTY and psmux ([#79](https://github.com/xSAVIKx/agent-signals/issues/79)) ([c86f779](https://github.com/xSAVIKx/agent-signals/commit/c86f7793b926d3ec52d9a8382fdf7b3c3adcf631))
* **probes:** add the agent kit commands on Windows ([#80](https://github.com/xSAVIKx/agent-signals/issues/80)) ([04677b4](https://github.com/xSAVIKx/agent-signals/commit/04677b4500b6ae6a1225a74cad428b68253dab07))
* **probes:** add the dispatcher and the test runner of the agent kit ([#76](https://github.com/xSAVIKx/agent-signals/issues/76)) ([b356fe8](https://github.com/xSAVIKx/agent-signals/commit/b356fe82b6c6c178b30f8db26cfdfbcb05bb50a0))
* **probes:** add the session steps on Windows ([#91](https://github.com/xSAVIKx/agent-signals/issues/91)) ([9cf1705](https://github.com/xSAVIKx/agent-signals/commit/9cf170502a98228a8741f625c888bcad26be6bcc))
* **probes:** add the step list, kit plan, kit start, kit step, kit check and kit edit ([#84](https://github.com/xSAVIKx/agent-signals/issues/84)) ([9e672a8](https://github.com/xSAVIKx/agent-signals/commit/9e672a8366acac728a4178bfb6c5c1c763c29e20))
* **probes:** add the test-session, first-run and operator steps ([#92](https://github.com/xSAVIKx/agent-signals/issues/92)) ([3b16ab8](https://github.com/xSAVIKx/agent-signals/commit/3b16ab815b2f6622604f5f312c9f5325b05247a7))
* **probes:** keep the kit with --get, and run a guided step with no key press ([#86](https://github.com/xSAVIKx/agent-signals/issues/86)) ([4518f6b](https://github.com/xSAVIKx/agent-signals/commit/4518f6b8062d5392dd5402a311b7d987a81544f7))
* **probes:** print the link type of each agent command on Windows ([#72](https://github.com/xSAVIKx/agent-signals/issues/72)) ([a928b86](https://github.com/xSAVIKx/agent-signals/commit/a928b86fd89a76a25c7459ce670ae50b9675d123))


### Bug Fixes

* **probes:** give each Windows kit command its arguments as an array ([#85](https://github.com/xSAVIKx/agent-signals/issues/85)) ([7097e19](https://github.com/xSAVIKx/agent-signals/commit/7097e194d7f71ecae026b0a396d6854c9df36959))
* **probes:** give the step scripts the kit folders, and keep the start time of each kit pid ([#78](https://github.com/xSAVIKx/agent-signals/issues/78)) ([c752b6d](https://github.com/xSAVIKx/agent-signals/commit/c752b6d49c50bb2b8082ce96d9606afcb7aa60aa))
* **scrub:** keep the paths below &lt;sandbox&gt;, and hide the agent temp folders ([#93](https://github.com/xSAVIKx/agent-signals/issues/93)) ([5bc1a38](https://github.com/xSAVIKx/agent-signals/commit/5bc1a389bad5f67cded97194818e4dbd66e6f540))

## [0.11.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.10.0...corpus-v0.11.0) (2026-11-01)


### Features

* **probes:** show the agy summaries status and the processes after a guided step ([#67](https://github.com/xSAVIKx/agent-signals/issues/67)) ([c0078f9](https://github.com/xSAVIKx/agent-signals/commit/c0078f952d5f64421f620ffbfdfa064b7dbd5d55))

## [0.10.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.9.1...corpus-v0.10.0) (2026-11-01)


### Features

* add fact 073, agy in the Debian VM of the Android Terminal app ([#63](https://github.com/xSAVIKx/agent-signals/issues/63)) ([ce0d3bd](https://github.com/xSAVIKx/agent-signals/commit/ce0d3bdfa6c6ea59c29f32711a1b8d85b4cfa542))


### Bug Fixes

* **probes:** skip the processes that start the kit when a guided step counts agent processes ([#66](https://github.com/xSAVIKx/agent-signals/issues/66)) ([afe26ac](https://github.com/xSAVIKx/agent-signals/commit/afe26acf00d2cd92a5ed2446d91f9a967c344ade))

## [0.9.1](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.9.0...corpus-v0.9.1) (2026-11-01)


### Bug Fixes

* **probes:** find the Cursor CLI as agent in any folder, and use agent in the guided step examples ([#60](https://github.com/xSAVIKx/agent-signals/issues/60)) ([5438087](https://github.com/xSAVIKx/agent-signals/commit/543808764d9400837224a6578b15b97704a9a157))
* **probes:** list the agent processes in a guided step, watch the whole agy folder, and skip the Claude status for other agents ([#62](https://github.com/xSAVIKx/agent-signals/issues/62)) ([e9de9cd](https://github.com/xSAVIKx/agent-signals/commit/e9de9cd3d544809e59b7a9658579157d4a157a08))

## [0.9.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.8.0...corpus-v0.9.0) (2026-10-31)


### Features

* add facts 066 to 069 from the probe kit on macOS and Ubuntu ([#53](https://github.com/xSAVIKx/agent-signals/issues/53)) ([6b0a86d](https://github.com/xSAVIKx/agent-signals/commit/6b0a86de152de4286cb30cbdb2bc4198a10ac387))
* add facts 070 to 072 from the probe kit on Windows ([#55](https://github.com/xSAVIKx/agent-signals/issues/55)) ([ed1ea21](https://github.com/xSAVIKx/agent-signals/commit/ed1ea218791edbf4bd1b7d4e062c8bc559ef8270))
* **probes:** add one-line starts of the kit for macOS, Linux and Windows ([#51](https://github.com/xSAVIKx/agent-signals/issues/51)) ([71a2470](https://github.com/xSAVIKx/agent-signals/commit/71a24701049d150b58021a79ed5fa84b2a77fccd))
* **probes:** attach the probe kit to each corpus release and download it in the one-liners ([#56](https://github.com/xSAVIKx/agent-signals/issues/56)) ([2b79a8e](https://github.com/xSAVIKx/agent-signals/commit/2b79a8e4ea2544d7514d12acea16a3d1c23d85ce))
* **probes:** print procStart of each Claude pid file with the start time from ps, sysctl and /proc ([#58](https://github.com/xSAVIKx/agent-signals/issues/58)) ([af68e66](https://github.com/xSAVIKx/agent-signals/commit/af68e66e1c649bbbd4c58c5181dfe2dbd7976048))
* **site:** add llms.txt, JSON indexes and Markdown copies for agents ([#47](https://github.com/xSAVIKx/agent-signals/issues/47)) ([6b91c06](https://github.com/xSAVIKx/agent-signals/commit/6b91c06f90504c8b8ea2c22939ebf6c81f5fa383))
* **site:** add Markdown, Claude and ChatGPT actions to each page ([#49](https://github.com/xSAVIKx/agent-signals/issues/49)) ([0b98b0a](https://github.com/xSAVIKx/agent-signals/commit/0b98b0a1953f9d4db863349e7d2b5cc62538decc))


### Bug Fixes

* **probes:** accept agent as a name of Cursor and refuse unknown agents in a guided step ([#54](https://github.com/xSAVIKx/agent-signals/issues/54)) ([b6a1997](https://github.com/xSAVIKx/agent-signals/commit/b6a1997a9eb6b16f010d1ba24795e3cef1ed618a))
* **probes:** hide Windows project paths, keys and names in the probe output ([#59](https://github.com/xSAVIKx/agent-signals/issues/59)) ([75d05ca](https://github.com/xSAVIKx/agent-signals/commit/75d05ca4a9adb5e7385fc66b47363dd46045ecfe))
* **probes:** keep probe variables out of the helpers, and fix two macOS checks ([#52](https://github.com/xSAVIKx/agent-signals/issues/52)) ([8ff5cbe](https://github.com/xSAVIKx/agent-signals/commit/8ff5cbe682eadddbbaaf2e2b05b5b3a22fa8d1c5))

## [0.8.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.7.0...corpus-v0.8.0) (2026-10-31)


### Features

* **site:** add a releases page and keep the corpus release as Latest ([#43](https://github.com/xSAVIKx/agent-signals/issues/43)) ([5e716c7](https://github.com/xSAVIKx/agent-signals/commit/5e716c7ac807a3fab604cb48582c642136bced4e))


### Bug Fixes

* **site:** keep tables and the navigation inside the screen, and put who and how first in the README ([#45](https://github.com/xSAVIKx/agent-signals/issues/45)) ([420ed0b](https://github.com/xSAVIKx/agent-signals/commit/420ed0b93a941b1a3e73748a1c8a8cb42ffb94b3))

## [0.7.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.6.0...corpus-v0.7.0) (2026-10-31)


### Features

* add 14 agents, a CODEX_HOME run and more Windows agents to the first-run CI ([#41](https://github.com/xSAVIKx/agent-signals/issues/41)) ([f0637e8](https://github.com/xSAVIKx/agent-signals/commit/f0637e8b2ebf7b5812e9db40b19e6b16ebb30bf6))
* **python:** add a Python library that loads the corpus ([#39](https://github.com/xSAVIKx/agent-signals/issues/39)) ([e655ac3](https://github.com/xSAVIKx/agent-signals/commit/e655ac378443f814e2bdfea4ad3a028028901dc2))

## [0.6.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.5.0...corpus-v0.6.0) (2026-10-31)


### Features

* add a ConPTY driver and a first-run scenario for Windows ([#37](https://github.com/xSAVIKx/agent-signals/issues/37)) ([5452c4b](https://github.com/xSAVIKx/agent-signals/commit/5452c4b261d778ce16b2bb3e597a744981fbdb2c))
* add the first screens of 16 more agents with no login ([#34](https://github.com/xSAVIKx/agent-signals/issues/34)) ([cf0649d](https://github.com/xSAVIKx/agent-signals/commit/cf0649d77573c58c052cea25db102d57ab1557a6))

## [0.5.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.4.0...corpus-v0.5.0) (2026-10-30)


### Features

* add Codex scenarios for a denial, interrupts, hooks and the daemon ([#30](https://github.com/xSAVIKx/agent-signals/issues/30)) ([7b6440e](https://github.com/xSAVIKx/agent-signals/commit/7b6440e690b8aeedbe294f0c8cc54545627194b3))
* add facts 031 to 035, more Claude Code waits and a resume ([#27](https://github.com/xSAVIKx/agent-signals/issues/27)) ([ca5740d](https://github.com/xSAVIKx/agent-signals/commit/ca5740d9a06ea49fac27bd4bd5d5c74686f46b9e))
* add the documentation website ([#28](https://github.com/xSAVIKx/agent-signals/issues/28)) ([3aa17bb](https://github.com/xSAVIKx/agent-signals/commit/3aa17bba1199a6774381de2fe73fc5312816310d))
* measure more agy 1.4.7 signals (facts 041 to 045) ([#26](https://github.com/xSAVIKx/agent-signals/issues/26)) ([5922f5a](https://github.com/xSAVIKx/agent-signals/commit/5922f5aa527bf72b8532b3f16aac503e4aebccf4))
* run the probes and scenarios on each free runner image, with facts 046 to 050 ([#25](https://github.com/xSAVIKx/agent-signals/issues/25)) ([793ee1b](https://github.com/xSAVIKx/agent-signals/commit/793ee1b7f7e3069fd6eb9f703afba2f845b37ddb))


### Bug Fixes

* keep version numbers out of the IP rule of the scrub ([#33](https://github.com/xSAVIKx/agent-signals/issues/33)) ([94fa3f5](https://github.com/xSAVIKx/agent-signals/commit/94fa3f5e8322cf7ebfa9cb5be9980325b2090316))

## [0.4.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.3.0...corpus-v0.4.0) (2026-10-30)


### Features

* add fact 030, the first start of four more agents ([#22](https://github.com/xSAVIKx/agent-signals/issues/22)) ([78bff0c](https://github.com/xSAVIKx/agent-signals/commit/78bff0c8277aa2fd560249ce923dc762f4a38b80))
* add the Copilot CLI and Gemini CLI probes for Linux and macOS ([#24](https://github.com/xSAVIKx/agent-signals/issues/24)) ([be4d524](https://github.com/xSAVIKx/agent-signals/commit/be4d524df1a1d0229e2e0ffc67c462723fd3fc7e))

## [0.3.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.2.0...corpus-v0.3.0) (2026-10-30)


### Features

* add Codex CLI 0.164.0 screens: idle, busy and the F2 Warnings view ([#17](https://github.com/xSAVIKx/agent-signals/issues/17)) ([de64562](https://github.com/xSAVIKx/agent-signals/commit/de64562ed2dea71c29efce58e5e6b15b89855c99))
* add fact 029, the first start of each agent with no login ([#20](https://github.com/xSAVIKx/agent-signals/issues/20)) ([4035d26](https://github.com/xSAVIKx/agent-signals/commit/4035d26b9e3da68be2695905bd0b776d325e9732))
* add the agy turn scenario and its fact ([#14](https://github.com/xSAVIKx/agent-signals/issues/14)) ([fa47abe](https://github.com/xSAVIKx/agent-signals/commit/fa47abe591c95ed9c75c4aa376310e33e500b70b))
* add the Claude permission scenario and its facts ([#12](https://github.com/xSAVIKx/agent-signals/issues/12)) ([c14c386](https://github.com/xSAVIKx/agent-signals/commit/c14c386494cb142dff5336c1a7b7c4c1d3e16731))
* add the Codex approval scenarios and their facts ([#13](https://github.com/xSAVIKx/agent-signals/issues/13)) ([0d336bd](https://github.com/xSAVIKx/agent-signals/commit/0d336bd2d0dd37a79d84ce6d42c9c69d67165181))
* add the Cursor CLI macOS probe and its first facts ([#8](https://github.com/xSAVIKx/agent-signals/issues/8)) ([1e7c981](https://github.com/xSAVIKx/agent-signals/commit/1e7c9810af5ea107868fe4691218191dd4bc4946))
* add the first-run scenario and the scenarios workflow ([#19](https://github.com/xSAVIKx/agent-signals/issues/19)) ([56e15b0](https://github.com/xSAVIKx/agent-signals/commit/56e15b0e5ee705795bdb28af1079835d8b746821))
* add the probes, the kit and the scrub for Linux and macOS ([#15](https://github.com/xSAVIKx/agent-signals/issues/15)) ([bfed8ab](https://github.com/xSAVIKx/agent-signals/commit/bfed8ab699548479b7dc74d00dc42e3f6f604f21))
* add the Windows probes, the Windows kit and the PowerShell scrub ([#16](https://github.com/xSAVIKx/agent-signals/issues/16)) ([b674c03](https://github.com/xSAVIKx/agent-signals/commit/b674c0383c636c8b40139027cdef545b74d1c6d6))

## [0.2.0](https://github.com/xSAVIKx/agent-signals/compare/corpus-v0.1.0...corpus-v0.2.0) (2026-10-24)


### Features

* add Codex CLI 0.163.0 screens and facts ([#5](https://github.com/xSAVIKx/agent-signals/issues/5)) ([3f65f0c](https://github.com/xSAVIKx/agent-signals/commit/3f65f0cdb7a84f7b8c61c6b67951219f7f9ffd06))
* **go:** add a Go library that loads the corpus ([#4](https://github.com/xSAVIKx/agent-signals/issues/4)) ([b033130](https://github.com/xSAVIKx/agent-signals/commit/b03313074f9b92e174053c8a7e6b34710e1b2d7d))

## 0.1.0 (2026-10-24)


### Features

* seed the corpus with the tg-bridge screens and facts ([#1](https://github.com/xSAVIKx/agent-signals/issues/1)) ([132edd3](https://github.com/xSAVIKx/agent-signals/commit/132edd34ff7e68b7b8ff15d5c16c21d8f1f0d992))
