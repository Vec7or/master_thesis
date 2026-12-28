#import "@preview/glossarium:0.5.10": gls, glspl
#import "04_architecture_figures.typ" as arch-fig

// Architecture decision record heading, numbered automatically. Reference it with @<label> to get "ADR-<n>".
#let adr(title, label) = [#counter("adr").step()#context [== ADR-#counter("adr").display(): #title]#metadata((kind: "adr"))#label]

= Overview
This chapter derives an architecture for the #gls("poc", first: false) based on the properties and assumptions stated in #ref(<prestudy>). The architecture and design decisions are documented using #gls("adr", first: false)s based on the markdown #gls("adr", first: false) templates from @adr-github. The decisions are based on the prestudy as well as on further research and analysis done for this chapter.

= Design process <sec-design-process>
The architecture started from the question of what remains of secure boot if the immutable root of trust is removed. @prop-replaceable-crypto rules out any primitive in code that cannot be replaced, so the fixed part of the boot chain cannot verify anything. Starting from this, the author worked out how trust can nevertheless be established and passed on. The resulting decisions are recorded in the ADRs below and were reviewed by two experts.

Only after the architecture was complete did the author come across the Device Identifier Composition Engine (DICE) of the Trusted Computing Group @tcg-dice. Its immutable part is kept minimal: on reset it measures the first mutable layer and derives a secret from that measurement before passing control to it. Each layer repeats this for the next. As in this architecture, the fixed part verifies no signatures and everything above it can be updated. That an independently developed industry standard arrived at the same core idea increases the confidence in the approach. The two differ in how trust is expressed. DICE always starts the next layer and a modified layer receives a different identity, which a remote party detects by attestation. In this architecture, the active generation enforces the verification of everything after it instead. DICE also binds the device to the hash function of its engine, which the selector of this architecture avoids by containing no cryptography at all.

Other boot chains fix more in their immutable part (#ref(<tab-similar-architectures>)). Those that verify keep their algorithms for the service life of the device. A fixed pair only helps if the right pair was chosen before shipping.

#figure(
  text(size: 8.5pt)[
    #set par(justify: false)
    #table(
      columns: (auto, 1fr, auto),
      inset: 4.5pt,
      align: left,
      table.header([*Immutable part*], [*Examples*], [*Fixed for the service life*]),
      [Verifies with a fixed algorithm], [nRF Secure Immutable Bootloader @nordic-nsib, TF-M BL1 @tfm-bl1], [One signature algorithm],
      [Verifies with a fixed pair], [wolfBoot hybrid mode @wolfboot-pq-docs], [Two signature algorithms],
      [Only measures], [DICE @tcg-dice], [One hash function],
      [Verifies nothing], [This architecture], [No cryptography],
    )
  ],
  caption: [Boot chains grouped by what their immutable part does],
) <tab-similar-architectures>

= ADRs

#adr([Boot stage in two slots behind a cryptography-free selector], <adr-boot-stage-slots>)
=== Context and problem statement
Every cryptographic primitive the boot chain depends on, including the hash function, has to be replaceable in the field. Code that cannot be replaced must therefore not verify anything itself (@prop-replaceable-crypto). Every replacement has to be power-fail safe, activate exactly the verified code and fall back if the new code does not work (@prop-safe-transition). The question is how the boot chain is laid out so that #gls("mcuboot", first: false) itself, which holds the verifier, can be replaced.

=== Considered options
+ *Single #gls("mcuboot", first: false), permanently locked.* #gls("mcuboot", first: false) is installed once and write-protected permanently at commissioning.
+ *Single #gls("mcuboot", first: false), updated in place.* #gls("mcuboot", first: false) is overwritten directly with its new version.
+ *Fixed #gls("mcuboot", first: false) core with verifier modules in two slots.* The exchangeable code is kept in two slots. The active slot verifies an update written into the passive slot and requests the switch. The fixed code only carries out the switch and falls back if the new code does not confirm a successful boot. The fixed code therefore needs no cryptography. In this option, the boundary between fixed and exchangeable code is drawn inside #gls("mcuboot", first: false): only the verifier is duplicated, while the core with its swap logic and image handling stays fixed.
+ *Fixed minimal anchor stage verifying two #gls("mcuboot", first: false) slots*, as done by some vendor SDKs, for example the nRF Secure Immutable Bootloader @nordic-nsib. A fixed stage executed after reset verifies the #gls("mcuboot", first: false) in the active of two slots with a signature on every boot before starting it.
+ *Two #gls("mcuboot", first: false) slots behind a cryptography-free selector.* The same two-slot principle as the fixed core with verifier modules, but the boundary is drawn around the whole of #gls("mcuboot", first: false): each slot holds a complete #gls("mcuboot", first: false) and only a minimal selector that starts the active slot and swaps the slots on request stays fixed.

=== Decision outcome
#figure(
  text(size: 8.5pt)[
    #set par(justify: false)
    #table(
      columns: (0.3fr, 1.4fr, auto, auto, 1fr, 1fr, 1fr),
      inset: 4.5pt,
      align: left,
      table.header(
        [*No.*],
        [*Option*],
        [*@prop-safe-transition*],
        [*@prop-replaceable-crypto*],
        [*Fixed code*],
        [*Changes to #gls("mcuboot", first: false)*],
        [*Flash for the boot chain*],
      ),
      [1], [Single #gls("mcuboot", first: false), permanently locked], [No transitions], [Violated], [All of #gls("mcuboot", first: false)], [None], [One #gls("mcuboot", first: false)],
      [2], [Single #gls("mcuboot", first: false), updated in place], [Violated], [Met], [None], [None], [One #gls("mcuboot", first: false)],
      [3], [Fixed core with verifier modules in two slots], [Met], [Met], [#gls("mcuboot", first: false) core with swap logic and image handling], [Split into core and modules with a custom interface], [One core, two verifier slots],
      [4], [Fixed anchor stage verifying two slots], [Met], [Violated], [Anchor stage with a signature verifier], [Minor, the anchor verifies the boot stage], [Anchor stage, two #gls("mcuboot", first: false) slots],
      [5], [Two slots behind a cryptography-free selector], [Met], [Met], [Minimal selector], [Verification of the passive slot, swap request, boot confirmation], [Selector, two #gls("mcuboot", first: false) slots],
    )
  ],
  caption: [Comparison of the considered boot chain layouts.],
) <tab-adr-boot-stage-slots>

- Option 1 freezes every verifier and every root for the service life, which violates @prop-replaceable-crypto.
- Option 2 can replace its cryptography, but has no fallback if the update is interrupted or the new version does not boot, which violates @prop-safe-transition.
- Option 4 is used by some vendor SDKs. It authenticates every stage it starts, so the boot chain does not depend on the write protection alone. However, its fixed verifier binds the device permanently to its signature scheme and hash function, which violates @prop-replaceable-crypto.

The two remaining options (3 and 5) both fulfil the properties. The fixed core with verifier modules saves flash, but the core with its swap logic and image handling stays fixed, so more code keeps its defects for the service life of the device and splitting #gls("mcuboot", first: false) requires a custom interface between core and modules. The cryptography-free selector is therefore chosen, at the cost of the flash for a second complete #gls("mcuboot", first: false).

The only fixed code is a selector executed directly after reset. It contains no cryptography and no verification root and is kept as small as possible, since every line in it carries any defect for the service life of the device. It starts #gls("mcuboot", first: false) from the active of two slots and swaps the slots when the active stage requests it. For an update, a new generation of #gls("mcuboot", first: false) is written into the passive slot by the application and activated as follows:

+ The active stage verifies the passive slot under a trusted root (@prop-root-transition) and checks its security version against the protected storage (@prop-revocation).
+ It requests the swap and resets immediately, without starting the application, so that the passive slot cannot be modified between verification and swap (@prop-safe-transition).
+ The selector swaps the slots or switches the active bank on hardware that supports this.
+ The new stage boots in test mode with the watchdog running. It verifies the application and only if this succeeds clears the test flag in the boot state and raises the security version, so the previous stage cannot run again (@prop-revocation). It then starts the application, which already ran before the update and is therefore known to work. If the new stage does not confirm itself, for example because the watchdog resets the device, the selector finds the test flag still set on the next boot and reverts to the previous stage.

The trust in each generation is thus established once, at installation, by its predecessor and preserved afterwards by the write protection. No fixed component needs to verify anything.

=== Consequences
- Good: no cryptographic primitive is bound to the device, including the hash function (@prop-replaceable-crypto).
- Good: #gls("mcuboot", first: false) is not split. Verifying the passive slot, the swap request and the boot confirmation are additions to it, so the changes stay close to upstream.
- Bad: the flash for a second #gls("mcuboot", first: false) slot, measured as part of #gls("rq", first: false) 3 (@prop-bounded-cost).
- Bad: the swap request and the active slot are protected only by the write protection, since the selector cannot verify them (@adr-write-protection). A failure of the write protection is an accepted risk.
- Bad: the selector can never be corrected and must therefore be minimal and thoroughly tested. Its size is stated as part of #gls("rq", first: false) 3.

#adr([Verification roots in the boot stage image], <adr-roots-in-boot-stage>)
=== Context and problem statement
The boot chain has to let the old and the new root overlap during a transition (@prop-root-overlap), adopt a new root only under a trusted one (@prop-root-transition) and revoke a root irreversibly (@prop-revocation). The question is where the trusted roots are kept and how they are adopted and revoked.

=== Considered options
+ *Roots in protected storage, changed by signed instructions.* The boot stage reads the trusted roots from protected storage. A new root is adopted by an instruction signed under a trusted root and a root is revoked by recording it in protected storage.
+ *Roots built into the boot stage image.* Each generation of #gls("mcuboot", first: false) contains the root it trusts together with its verifier. A new root is adopted by installing a generation that contains it, which its predecessor verifies (@adr-boot-stage-slots). A root is revoked by installing a generation without it and raising the security version.

=== Decision outcome
#figure(
  text(size: 8.5pt)[
    #set par(justify: false)
    #table(
      columns: (auto, 1.2fr, 1fr, 1fr, 1fr),
      inset: 4.5pt,
      align: left,
      table.header(
        [*No.*],
        [*Option*],
        [*Root change*],
        [*Protected storage*],
        [*Additional code in the boot stage*],
      ),
      [1], [Roots in protected storage], [Signed instruction, boot stage update for a new scheme], [Roots, revocation records and security version], [Instruction format, parser and storage management],
      [2], [Roots in the boot stage image], [Boot stage update], [Security version only], [None beyond @adr-boot-stage-slots],
    )
  ],
  caption: [Comparison of the considered ways to keep the verification roots.],
) <tab-adr-roots-in-boot-stage>

- Option 1 adds a second way of changing the trusted roots next to the boot stage update, with its own signed format, parser and protected storage. A root of a new scheme still needs a boot stage update, since its verifier is code. Protected storage is scarce and every root and revocation record consumes part of it (@prop-bounded-cost).

*Option 2 is therefore chosen*: the trusted root is part of each #gls("mcuboot", first: false) generation. Adopting or revoking a root is a boot stage update as defined in @adr-boot-stage-slots. Revocation becomes irreversible through the security version in protected storage: once a generation without the revoked root has confirmed, no generation that still trusts it can run again (@prop-revocation). Application images signed under any root other than that of the active generation are rejected.

=== Consequences
- Good: the verifier, the root and the hash function are all replaced by one mechanism, the boot stage update.
- Good: protected storage only has to hold the security version.
- Bad: every root change requires a boot stage update, even if only a key is replaced and the scheme stays the same.
- Bad: if the security version is stored in fuses, their number bounds the number of boot stage generations over the service life (@prop-bounded-cost).

#adr([Write protection required from the platform], <adr-write-protection>)
=== Context and problem statement
The selector of @adr-boot-stage-slots cannot verify anything, so the active slot and the swap request are protected only by write protection. The selector, the active slot and the swap request must therefore not be writable by the application, while the application needs the flash controller to store downloaded updates in the passive slot. With TrustZone, the application denotes the non-secure application. The question is which write protection the architecture requires from the platform.

=== Considered options
+ *Permanent protection set at commissioning.* The boot chain regions are write-protected permanently when the device is commissioned, for example through option bytes.
+ *Address-range protection configured by the boot chain.* Before handing over, the boot chain restricts the application's write access to the address range of the boot chain regions, for example with the #gls("mpu", first: true).
+ *Protection of the write path that the application cannot release.* Before the application runs, every write by the application to the boot chain regions is blocked, including writes through the flash controller. The application has no means to release this protection.

=== Decision outcome
#figure(
  text(size: 8.5pt)[
    #set par(justify: false)
    #table(
      columns: (auto, 1.2fr, 1fr, 1fr, 1fr),
      inset: 4.5pt,
      align: left,
      table.header(
        [*No.*],
        [*Option*],
        [*Protects the boot chain from the application*],
        [*Allows replacing the boot stage (@adr-boot-stage-slots)*],
        [*Passive slot writable by the application*],
      ),
      [1], [Permanent protection set at commissioning], [Yes], [No], [Yes],
      [2], [Address-range protection configured by the boot chain], [No, bypassed through the flash controller and reconfigurable by privileged code], [Yes], [Yes],
      [3], [Protection of the write path that the application cannot release], [Yes], [Yes], [Yes],
    )
  ],
  caption: [Comparison of the considered levels of write protection.],
) <tab-adr-write-protection>

- Option 1 prevents the replacement of the boot stage that @adr-boot-stage-slots relies on.
- Option 2 does not protect the flash reliably. The #gls("mpu", first: false) only checks accesses of the processor against their address. Flash pages are erased, and on some devices also programmed, by passing the target page to registers of the flash controller, so the #gls("mpu", first: false) never sees which page is affected. The flash controller cannot be blocked completely either, since the application needs it to write updates into the passive slot. In addition, privileged application code can reconfigure the #gls("mpu", first: false).

Only protection of the write path protects the boot chain while leaving the passive slot writable. The architecture therefore requires that the selector, the active slot and the swap request are protected against writes by the application on every boot before the application runs and that the application cannot release the protection. It must be applicable at page granularity, since it has to follow whichever slot is active. The architecture does not prescribe a mechanism. Two common ones meet the requirement:

- *Flash controller lock until reset.* The active stage locks the regions in the flash controller. Only a reset clears the lock, after which the active stage sets it again before the application runs.
- *TrustZone isolation.* The secure firmware assigns the regions and the flash controller to the secure state when it starts, so the non-secure application can write to the passive slot only through a service of the secure state. The protection is then enforced by the secure firmware, which must only accept writes to the passive slot. On devices that offer both mechanisms, the active stage additionally sets the flash controller lock before it hands over, so that not even the secure firmware can write to the boot chain.

The mechanism used by the #gls("poc", first: false) is chosen together with its platform in the construction chapter.

=== Consequences
- Good: the architecture is not tied to a specific mechanism and carries over to any device that meets the requirement.
- Bad: devices that only offer persistent write protection in option bytes or only coarse sector granularity and no TrustZone cannot be supported.
- Bad: on devices with TrustZone but no flash controller lock, the integrity of the boot chain after handover also depends on the secure firmware.

#adr([Combination of signatures], <adr-signature-combination>)
=== Context and problem statement
A signature scheme may turn out to be weak during the service life of a device. The architecture can answer this in two ways: by migration, where a new root is adopted under a trusted root (@prop-root-transition) and the weakened one is revoked (@prop-revocation), or by combining signatures so that a single broken scheme does not suffice for a forgery. Migration is available in any case. But migration covers a weakness only if the weakness becomes known and the device is migrated before the weakness can be exploited in practice. The question of this ADR is whether signatures are additionally combined, so that a break exploited before its disclosure is covered as well.

=== Considered options
+ *A single signature per image.* Every image, including boot stage images, carries a signature under the root of the generation that verifies it. A single valid signature suffices.
+ *Classical and post-quantum signature combined*, as recommended by #gls("bsi", first: false) @bsi-tr-02102-1. Every image carries a classical and a post-quantum signature and both have to be valid.
+ *Two post-quantum signatures required.* Every image carries signatures under two different post-quantum schemes and both have to be valid.
+ *A designated root for the boot chain.* New boot stage generations may only be signed under one designated root, while applications may also be signed under other roots.

=== Decision outcome
#figure(
  text(size: 8.5pt)[
    #set par(justify: false)
    #table(
      columns: (auto, 1.3fr, 1fr, 1fr, 1fr, 1fr),
      inset: 4.5pt,
      align: left,
      table.header(
        [*No.*],
        [*Option*],
        [*Undisclosed break of one scheme*],
        [*Undisclosed break of the hash function*],
        [*Cost on the device*],
        [*Cost on the signer*],
      ),
      [1], [Single signature under the root of the generation], [Not covered], [Not covered], [One verifier, one verification], [One key infrastructure per scheme],
      [2], [Classical and post-quantum combined], [Covered only while the classical scheme holds], [Not covered], [Two verifiers, two verifications], [Classical and post-quantum key infrastructure],
      [3], [Two post-quantum signatures], [Covered], [Not covered], [Two verifiers, two verifications], [Two post-quantum key infrastructures in parallel],
      [4], [Single designated root for the boot chain], [Covered only for boot stage images and only if the broken scheme is not that of the designated root], [Not covered], [One verifier, designation stored on the device], [Two roles per root, migration of the designation],
    )
  ],
  caption: [Comparison of the considered signature combinations.],
) <tab-adr-signature-combination>

- Option 2 depends on a classical signature, which, following the #gls("nsa", first: false) advisory of December 2026 to accelerate the transition, cannot be trusted over the service life of a device. Once the classical scheme falls, option 2 offers the same protection as option 1 at a higher cost on the device and the signer.
- Option 3 covers an undisclosed break of one post-quantum scheme, but not a break of the hash function, since both signatures cover the same digest. Each root then consists of two schemes, so the device holds two verifiers and verifies twice on every boot. During a migration, the old and the new root are both in use and the signer operates up to four key infrastructures in parallel.
- Option 4 requires a generation to trust more than one root. In @adr-roots-in-boot-stage, each generation trusts exactly one root, which verifies both new generations and applications. Option 4 also only protects boot stage images and only as long as the scheme of the designated root holds. A forged application still runs, controls the update channel and can withhold the migration. So it adds complexity for little gain.

*Option 1 is therefore chosen*: every image carries a single signature under the root of the generation that verifies it. The only exception is the bridge image of @adr-bridge-application, which carries one signature for each of two generations. The risk of a weak post-quantum scheme is answered by crypto agility rather than by combination, for the following reasons:

- *Simplicity.* The signer operates one key infrastructure per scheme and the device verifies one signature per image.
- *Limited gain of a combination.* No option covers an undisclosed break of the hash function. A combination therefore buys only partial protection against undisclosed breaks, at the cost of a second signature and verification per image (@prop-bounded-cost).
- *Agility is needed anyway.* Disclosed breaks and a break of the hash function can only be answered by migration (@prop-replaceable-crypto). A combination would come on top of crypto agility, not replace it.
- *Pace of the field.* Discoveries affecting cryptographic systems are accelerating. The #gls("nsa", first: false) advisory of December 2026 cited discoveries that frontier AI companies had disclosed to the U.S. government @nsa-pqc-press-release. In the same weeks, a quantum algorithm against the lattice problems underlying #gls("ml-dsa", first: false) was published @anthropic-galactic-lattice. A combination chosen today rests on assumptions that may not hold over the service life of a device, so it offers no lasting protection either. What decides is how fast a device can be migrated. A single signature per image keeps the migration as simple as possible.

This accepts the risk of a break that is exploited before it becomes known, in exchange for a considerably simpler architecture and signing process. No option removes this risk completely, since none covers a break of the hash function. The architecture therefore does not rely on a fixed combination but on migrating quickly once a weakness is disclosed. The manufacturer has to migrate its devices as soon as possible after a disclosure.

=== Consequences
- Good: a single key infrastructure per scheme on the signer side and a single verification per image on the device.
- Good: each generation trusts a single root without roles, so the device stores no designation that would itself have to be migrated.
- Bad: a break of any trusted scheme or of the hash function that is exploited before its disclosure is not covered.
- Bad: a device that is not migrated in time stays exposed until its migration, as with any other disclosed vulnerability.
- Bad: a device that already executed a forged image cannot be assumed recoverable in the field, since that image controls the update channel and can withhold the migration.

#adr([Bootable application during a boot stage update], <adr-bridge-application>)
=== Context and problem statement
A new generation of #gls("mcuboot", first: false) may no longer contain the verifier of the old root, for example to save flash in the boot slot (@prop-bounded-cost) or to remove the code of a weakened scheme. During a boot stage update, the installed application has to boot under the active generation before the swap and under the new generation after the swap. If the new generation does not confirm a successful boot, the selector falls back to the previous generation, which has to boot the application as well (@prop-safe-transition). Only after confirmation is the security version raised, so the previous generation can no longer run (@prop-revocation). The question is how the installed application stays bootable under both generations during this window.

=== Considered options
+ *Boot stage first, old verifier kept.* Each new generation keeps the verifiers of all roots that are still trusted. The installed application, signed under the old root, boots under both generations. It is re-signed under the new root only after the new generation has confirmed.
+ *Bridge application signed under both roots.* The application image that brings the boot stage update carries one signature under the old root and one under the new root. Each generation accepts the image if the signature under the root it trusts is valid and ignores the other one. If the new generation also replaces the hash function, the image carries a digest under each hash function and each signature covers the digest of its own generation.
+ *Boot stage and application updated together.* The new generation and an application signed only under the new root are installed in one step.

=== Decision outcome
#figure(
  text(size: 8.5pt)[
    #set par(justify: false)
    #table(
      columns: (auto, 1.2fr, 1fr, 1fr, 1fr, 1fr),
      inset: 4.5pt,
      align: left,
      table.header(
        [*No.*],
        [*Option*],
        [*Fallback to the previous generation (@prop-safe-transition)*],
        [*New generation may drop the old verifier*],
        [*Cost on the device*],
        [*Cost on the signer*],
      ),
      [1], [Boot stage first, old verifier kept], [Met], [No], [Old verifier in every generation until the old root is revoked], [One signature per image],
      [2], [Bridge application signed under both roots], [Met], [Yes], [Image format with more than one signature and, after a hash change, more than one digest], [Bridge image signed under two roots],
      [3], [Boot stage and application updated together], [Violated, the previous generation cannot boot the new application], [Yes], [Old generation keeps an image it cannot verify, new generation installs it after the switch], [One signature per image],
    )
  ],
  caption: [Comparison of the considered ways to keep the application bootable during a boot stage update.],
) <tab-adr-bridge-application>

- Option 1 binds every new generation to the verifier of the old root until that root is revoked. The boot slot has to hold both verifiers and the old one stays in the boot chain, although the migration exists to replace it.
- Option 3 leaves the previous generation without a bootable application if the new generation does not confirm, which violates @prop-safe-transition.

*Option 2 is therefore chosen*: the application that brings a boot stage update is signed under the old and the new root. The two signatures are alternatives: each generation verifies only the signature under the root it trusts. If the hash function changes with the new generation, the bridge image also carries one digest per hash function, so that each generation can compute and check the digest its own signature covers. This is a migration measure, not a security measure. Unlike the combinations rejected in @adr-signature-combination, no boot requires two valid signatures, so the decision there that a single valid signature suffices still holds. The bridge image is only as strong as the weaker of the two roots, which is acceptable because the old root is still trusted during the window anyway. Once the new generation has confirmed, later application images carry a single signature under the new root again.

=== Consequences
- Good: a new generation only needs the verifier of the root it trusts, which keeps the boot slot small (@prop-bounded-cost).
- Good: the fallback to the previous generation always finds a bootable application (@prop-safe-transition).
- Bad: the signer signs the bridge image under two roots. The image format has to carry more than one signature and, if the hash function changes, more than one digest.
- Bad: a boot stage update is always delivered together with a bridge application.

== Architecture Review
An architectural review of the high-level architecture defined in this chapter was done with two experts, one in the field of embedded systems and one in the field of cryptography. The feedback received was mostly positive. There were some inputs which were taken into consideration for the final architecture. See #ref(<architecture-review-breitenmoser>) and #ref(<architecture-review-tschudi>) for more details.

= Resulting Architecture
== System Overview
The decisions above combine into a boot chain with a single fixed component. @fig-boot-chain shows its components and how trust passes between them. The selector starts the active #gls("mcuboot", first: false) generation without verifying it, since it contains no cryptography (@adr-boot-stage-slots). The active generation verifies the application on every boot. It verifies a new generation in the passive slot each time the application requests a boot stage update and rejects it if the verification fails. A generation is therefore only verified before the swap and never again once it is active. From then on, it is protected only by the write protection (@adr-write-protection). Each generation brings its own verifier, root and hash function (@adr-roots-in-boot-stage). The only value outside the flash is the security version in protected storage.

#figure(
  arch-fig.boot-chain,
  caption: [Boot chain and chain of trust. Double arrows denote signature verification, dashed arrows a swap or an access to protected storage.],
) <fig-boot-chain>


@fig-flash-layout lists the flash regions, who writes each of them and how they are protected. Only the selector, the active boot slot and the boot state are write-protected. All other regions may be written by the application, since everything in them is verified before it is activated or started.

#figure(
  arch-fig.flash-layout,
  kind: image,
  caption: [Flash regions of the boot chain, coloured as in @fig-boot-chain. The order and sizes of the regions of the #gls("poc", first: false) follow in the construction chapter.],
) <fig-flash-layout>

The selector itself is a small state machine (@fig-selector-states). It reads the swap flag and the test flag from the boot state and never verifies anything. Swap and revert can be interrupted by a power loss at any point and are resumed on the next boot (@prop-safe-transition). A new generation that does not confirm itself is reverted on the next reset.

#figure(
  arch-fig.selector-states,
  caption: [States of the selector. All transitions are triggered by a reset.],
) <fig-selector-states>

@fig-migration-sequence shows a complete migration from the root of #gls("mcuboot", first: false) generation N to that of generation N+1. First the bridge application is installed as an ordinary application update under generation N (@adr-bridge-application). It then downloads generation N+1, which generation N verifies and activates. Generation N+1 verifies the bridge application through the applications second signature and confirms itself only if this succeeds. From then on, images are signed under the new root only.

#figure(
  arch-fig.migration-sequence,
  caption: [Migration from the root of generation N to that of generation N+1, coloured as in @fig-boot-chain. Dashed arrows denote accesses to protected storage.],
) <fig-migration-sequence>

== Platform requirements <sec-platform-requirements>
The architecture relies on two mechanisms it cannot provide itself. It therefore requires them from the platform:

- *Write protection* (@adr-write-protection). The selector, the active boot slot and the boot state must be protected against writes by the application on every boot before the application runs. The protection must be applicable at page granularity and the application must not be able to release it. It realises @prop-boot-chain-integrity for everything the selector cannot verify.
- *Protected storage* (@adr-roots-in-boot-stage). The security version must be kept in storage that the application cannot reset, such as one-time programmable fuses or a monotonic counter. It makes revocation irreversible (@prop-revocation). Its capacity bounds the number of boot stage generations over the service life (@prop-bounded-cost).

== Accepted risks <sec-accepted-risks>
The architecture accepts the following risks:

- *Failure of the write protection.* The selector verifies nothing, so an attacker who bypasses the write protection can replace the active generation with code that skips verification (@adr-boot-stage-slots). The security of the boot chain therefore reduces to the write protection of the platform.
- *Missing protected storage.* On a platform without storage that cannot be reset, the security version can only be kept in write-protected flash. Revocation then holds only as long as the write protection does.
- *Break exploited before the device has left the broken root* (@fm-undisclosed-break, @fm-root-takeover). Until then, the attacker can have forged images accepted or authorise a root of their own (@adr-signature-combination).
- *Devices that miss migrations* (@fm-missed-migration). A device that misses migrations over an extended period still trusts a root that may be broken by then, so an attacker can forge images it accepts. Such a device carries other unpatched vulnerabilities as well. On-site service can bring it back to a current root only as long as it has not been taken over. A device on which an attacker has already installed a forged boot stage may not be recoverable and has to be replaced.


== Limitations <sec-limitations>
The architecture does not address the following:

- *Rollback under a trusted root.* The architecture prevents images and boot chain code under a revoked root from running again (@prop-revocation). It does not prevent rollback of the application to an older version signed under a root that is still trusted. This concerns secure boot independently of the verification root and is left to the update mechanism.
- *Compromised signing key.* A compromised key also forces a root migration, but the boot chain cannot distinguish the manufacturer from the holder of a stolen key. Like an attacker after a break (@fm-root-takeover), the holder can authorise a root of their own. Detecting and answering such a compromise lies with the manufacturer.
