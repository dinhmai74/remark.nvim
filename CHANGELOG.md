# Changelog

## [1.6.0](https://github.com/smnatale/remark.nvim/compare/v1.5.0...v1.6.0) (2026-12-19)


### Features

* allow RemarkClear to skip the question ([#49](https://github.com/smnatale/remark.nvim/issues/49)) ([147ad1e](https://github.com/smnatale/remark.nvim/commit/147ad1eac79f482d704568a94609a2e1712379b0))

## [1.5.0](https://github.com/smnatale/remark.nvim/compare/v1.4.0...v1.5.0) (2026-12-18)


### Features

* [#11](https://github.com/smnatale/remark.nvim/issues/11) keep reviews between sessions ([#51](https://github.com/smnatale/remark.nvim/issues/51)) ([02bf692](https://github.com/smnatale/remark.nvim/commit/02bf69212ba775492b29d4ef3a8ef027d5233899))
* [#52](https://github.com/smnatale/remark.nvim/issues/52) ask to start a new review on another branch ([#55](https://github.com/smnatale/remark.nvim/issues/55)) ([884cd4c](https://github.com/smnatale/remark.nvim/commit/884cd4c6fb6159fe1cad1cd26d14927e87330828))

## [1.4.0](https://github.com/smnatale/remark.nvim/compare/v1.3.1...v1.4.0) (2026-12-07)


### Features

* wrote remarks in a markdown float ([#46](https://github.com/smnatale/remark.nvim/issues/46)) ([a80d677](https://github.com/smnatale/remark.nvim/commit/a80d677e47927839102cb9173187a9cd034a61db))

## [1.3.1](https://github.com/smnatale/remark.nvim/compare/v1.3.0...v1.3.1) (2026-12-07)


### Bug Fixes

* stopped reporting a created github review as a failed export ([#43](https://github.com/smnatale/remark.nvim/issues/43)) ([7c39038](https://github.com/smnatale/remark.nvim/commit/7c390381118ac97feb0a6c3e15e28342e356631e))
* turned remarks on deleted lines into file remarks ([#45](https://github.com/smnatale/remark.nvim/issues/45)) ([16f8a6d](https://github.com/smnatale/remark.nvim/commit/16f8a6db0931aa8704ce14ae07ecde4ffcd66e60))

## [1.3.0](https://github.com/smnatale/remark.nvim/compare/v1.2.0...v1.3.0) (2026-12-04)


### Features

* added virtual text for remarks ([#37](https://github.com/smnatale/remark.nvim/issues/37)) ([2b1718f](https://github.com/smnatale/remark.nvim/commit/2b1718f4f91e17f821d69150e579dc65bf111af1))

## [1.2.0](https://github.com/smnatale/remark.nvim/compare/v1.1.1...v1.2.0) (2026-12-04)


### Features

* added quickfix and loclist exporters ([#34](https://github.com/smnatale/remark.nvim/issues/34)) ([0851cdb](https://github.com/smnatale/remark.nvim/commit/0851cdb42beb3e10ac6d2e17e6663f1519c69366))


### Bug Fixes

* made copied gh command work in any shell ([#36](https://github.com/smnatale/remark.nvim/issues/36)) ([76c611a](https://github.com/smnatale/remark.nvim/commit/76c611a34a7100c4afa15b6e478a2c601e71b773))

## [1.1.1](https://github.com/smnatale/remark.nvim/compare/v1.1.0...v1.1.1) (2026-11-30)


### Bug Fixes

* default line2 to line1 in capture ([#28](https://github.com/smnatale/remark.nvim/issues/28)) ([552a84b](https://github.com/smnatale/remark.nvim/commit/552a84be3e27420203b4b007c139c436600dc144))
* unquote git quoted paths in parse_diff ([#31](https://github.com/smnatale/remark.nvim/issues/31)) ([ab48d8b](https://github.com/smnatale/remark.nvim/commit/ab48d8bf05b43a9eae265f8360231e5c9e523394))

## [1.1.0](https://github.com/smnatale/remark.nvim/compare/v1.0.0...v1.1.0) (2026-11-29)


### Features

* commenting on an existing remark edits it ([#19](https://github.com/smnatale/remark.nvim/issues/19)) ([8a3818a](https://github.com/smnatale/remark.nvim/commit/8a3818a8fbf9da6d0d7027c3b379b9306fb6e1d9))

## [1.0.0](https://github.com/smnatale/remark.nvim/compare/v0.3.0...v1.0.0) (2026-11-28)


### Features

* add :checkhealth remark ([#17](https://github.com/smnatale/remark.nvim/issues/17)) ([b35cc09](https://github.com/smnatale/remark.nvim/commit/b35cc093483749b137b44f4742e40d2bb6efeee3))

## [0.3.0](https://github.com/smnatale/remark.nvim/compare/v0.2.0...v0.3.0) (2026-11-28)


### Features

* add github.mode to create the pending review directly ([#14](https://github.com/smnatale/remark.nvim/issues/14)) ([e7b9941](https://github.com/smnatale/remark.nvim/commit/e7b99416eaffcea6e58101dd8cf77f23d5e4a753))
* open the pr after creating the review w/ github.open ([#16](https://github.com/smnatale/remark.nvim/issues/16)) ([d839bfe](https://github.com/smnatale/remark.nvim/commit/d839bfedc64d457f8d3f70bae0914dc0dfe0364c))

## [0.2.0](https://github.com/smnatale/remark.nvim/compare/v0.1.2...v0.2.0) (2026-11-28)


### Features

* show just the file name in remark prompts ([#8](https://github.com/smnatale/remark.nvim/issues/8)) ([7e30c4b](https://github.com/smnatale/remark.nvim/commit/7e30c4b8b838e9f34cb06afb0bd13d6136984ed6))


### Bug Fixes

* refuse remarks in non-file buffers like zdiff ([#10](https://github.com/smnatale/remark.nvim/issues/10)) ([c6012b2](https://github.com/smnatale/remark.nvim/commit/c6012b2a294002d35fd131d54695f13ae34bfff8))

## [0.1.2](https://github.com/smnatale/remark.nvim/compare/v0.1.1...v0.1.2) (2026-11-27)


### Bug Fixes

* deleting the last line of a commented range pulls in the next line ([#6](https://github.com/smnatale/remark.nvim/issues/6)) ([7bd2c7a](https://github.com/smnatale/remark.nvim/commit/7bd2c7ac718bb57342aa5fc32b4adc072ba5c9b1))

## [0.1.1](https://github.com/smnatale/remark.nvim/compare/v0.1.0...v0.1.1) (2026-11-27)


### Bug Fixes

* remarks point at the wrong file after :cd ([3e12286](https://github.com/smnatale/remark.nvim/commit/3e12286290a1e880e49407184b365ad7d84d966b))
