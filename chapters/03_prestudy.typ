#import "@preview/glossarium:0.5.10": gls, glspl

// A property P<n> of the boot architecture. The label makes it referenceable: @prop-... renders as "P<n>".
#let property(title, label) = [#counter("property").step()#metadata((kind: "property"))#label *P#context counter("property").display() --- #title.*]

= Overview
This prestudy answers #gls("rq", first: false) 1 of the task, which asks which properties a firmware secure boot architecture must provide to allow the verification root to be migrated after deployment on a long-lived constrained device. In doing so it also prepares the two remaining #glspl("rq", first: false): it establishes against which state of the art the architecture of #gls("rq", first: false) 2 has to be built and it selects the post-quantum signature schemes whose cost is measured in #gls("rq", first: false) 3.

The chapter is structured in three steps:
- The first part reviews the state of the art. From this the gap this work addresses is stated.
- The second part selects the signature schemes to be examined.
- The third part derives the list of properties a crypto-agile boot architecture has to provide, which serves as the specification against which the #gls("poc", first: false) is designed in #ref(<architecture>) and verified later.

= State of the art <sec-state-of-the-art>

== Post-quantum support in upstream MCUboot
Upstream #gls("mcuboot", first: false) acknowledges the problem but has not resolved it. A discussion thread on post-quantum support has been open since 2021 and still sees activity, yet no maintainer has committed to a roadmap @mcuboot-pqc-discussion. The only concrete contribution is a single pull request adding #gls("lms", first: true) verification, which has been open since April 2026 @mcuboot-lms-pr.

The narrow scope of that pull request reflects the crypto backend beneath it. The PSA driver layer MCUboot builds against exposes only a limited subset of #gls("ml-dsa", first: true): experimental, restricted to ML-DSA-87 and not yet reachable from applications. #gls("lms", first: false) is likewise available in a single parameter set and it is that parameter set the pull request adopts @tf-psa-crypto.

Independent of which schemes the backend offers, upstream #gls("mcuboot", first: false) fixes the verification root when the bootloader is built. The signature type is a compile-time option and a build that selects more than one is rejected with the error "Only a single signature type is supported!" @mcuboot-image-validate. Neither the design documentation nor the image validation code provides a mechanism for revoking a key or for changing the signature type of a deployed device @mcuboot-design. Changing the verification algorithm therefore means replacing the bootloader itself, the one component of the boot chain that has no fallback if its update is interrupted.

== Vendor ports and competing bootloaders
Outside the upstream project, parts of the problem are solved in ways that do not transfer. The Renesas RA vendor port of #gls("mcuboot", first: false) documents verification with ML-DSA-44, ML-DSA-65 and ML-DSA-87 over Mbed TLS @renesas-fsp-mcuboot. The parameter coverage thus exceeds what the upstream backend offers, but the support is maintained in a vendor-specific #gls("sdk", first: true) rather than upstream and does not carry over to other platforms. The competing bootloader wolfBoot supports #gls("ml-dsa", first: false), #gls("lms", first: false)/#gls("hss", first: true) and #gls("xmss", first: true), as well as a hybrid mode in which a classical and a post-quantum signature are verified sequentially @wolfboot-pq-docs, with published verification figures for a Cortex-M7 class device @wolfboot-imx95. That hybrid mode is instructive, because it demonstrates the limitation this work targets: it fixes both algorithms at manufacturing time and therefore hardens a device against the arrival of quantum computers only if the correct pair was chosen before shipping. It does not allow the verification root of an already deployed device to be migrated.

== Published cost measurements
The cost of post-quantum signatures on constrained hardware is likewise partly known. Algorithm-level benchmarks for #gls("ml-dsa", first: false) exist for the Cortex-M33 class @riou-mldsa-benchmarking. Additionally a short paper reports secure boot measurements showing that software-only ML-DSA-87 verification is over 10 times slower than hardware-accelerated #gls("ecdsa", first: true) @ricardini-pq-secure-boot. The effect of post-quantum signatures on #gls("suit", first: true) based updates for constrained devices was examined on a different operating system and update stack as early as 2021 @banegas-pq-suit.

== Root migration in other systems
#text(fill: rgb("#cc0000"))[ToDo: prior art on adopting and revoking verification roots outside constrained bootloaders and why it does or does not transfer to a constrained device. Candidates:
- UEFI Secure Boot: db/dbx signature databases, revocation via dbx updates
- Android Verified Boot: rollback indexes in tamper-evident storage
- TUF / Uptane: root metadata rotation, new root signed by the old root threshold
- RFC 7696: guidelines for cryptographic algorithm agility
- NIST guidance on crypto agility
- ideally a few peer-reviewed papers on secure boot or crypto agility
]

== Resulting gap
Two things have been identified that are missing. First, a measurement of these costs inside the MCUboot boot path itself, covering the flash footprint of the verification code as well as the RAM consumption of the full image validation routine. Second, an architecture that keeps the verification root migratable after deployment.

= Signature Scheme Selection
This part covers the second step of the chapter: deciding which post-quantum signature schemes the #gls("poc", first: false) should implement and measure. The selection is made against standardised specifications, not against the research literature. The standardised schemes have undergone years of public cryptanalysis during the standardisation process, which makes them the most thoroughly examined candidates available for a device with an extended lifetime, even though, as argued below, their security cannot be taken as permanent.

== The #gls("nist", first: false) portfolio
#gls("nist", first: false) is the standards body of the United States and runs the standardisation process that produced the #gls("pqc", first: false) portfolio. Its publications are the de facto reference for cryptographic standardisation. This work therefore takes them as the authority on which schemes count as standardised. Where the standards leave a choice, such as between parameter sets, the recommendations of the #gls("bsi", first: true) are consulted as well. #gls("nist", first: false) is the leading authority in the United States and #gls("bsi", first: false) in Europe. Both have considerable influence on the products deployed in their markets. The portfolio has a classical half and a post-quantum half and both parts are needed for the migration this work aims to enable. FIPS 186-5, the most recent standard of the classical half approves three signature techniques: #gls("rsa", first: true), #gls("ecdsa", first: false) and #gls("eddsa", first: true) @fips-186-5. These are the schemes upstream #gls("mcuboot", first: false) implements today, so this standard defines the baseline against which the cost figures of #gls("rq", first: false) 3 are reported and the verification root the architecture of #gls("rq", first: false) 2 has to be able to migrate away from. All three approved techniques rest on the hardness of integer factorisation or of the discrete logarithm and are therefore broken by #gls("shor", first: true).

On the post-quantum side, four standardisation tracks exist, the first three of which are relevant here. #gls("ml-dsa", first: false) is specified in FIPS 204 and is the general-purpose recommendation. It is a module-lattice scheme, stateless, with no constraint on the number of signatures a key may produce @fips-204. #gls("slh-dsa", first: true) is specified in FIPS 205 and is positioned as the conservative alternative, a hash-based construction that is likewise stateless and whose security rests on the properties of its hash function @fips-205.

The third track is older and approved under conditions. SP 800-208 approves the stateful hash-based schemes #gls("lms", first: false) and #gls("hss", first: false), specified in RFC 8554 @rfc-8554, as well as #gls("xmss", first: false) and #gls("xmss-mt", first: true), specified in RFC 8391 @rfc-8391. This was done ahead of the FIPS portfolio and with the restrictions attached @nist-sp800-208:

- *Hash functions and parameter sets.* Only certain hash functions and parameter sets are approved.
- *Hardware module for key generation and signing.* Implementations of key generation and signing may only be validated for use inside hardware cryptographic modules.
- *No export of private keying material.* The module must not allow private keying material to be exported, not even in encrypted form.
- *State committed before the signature is released.* On accepting a signing request the module must increment the leaf index of the private key, $q$ in #gls("lms", first: false) and `idx` in #gls("xmss", first: false), and write the incremented value to non-volatile storage before it releases a signature or accepts a further request.
- *Redundancy through multiple trees rather than copies.* Because private keys cannot be copied, tolerating the failure of a signing module requires either several independent keys that verifiers all accept or one #gls("hss", first: false) or #gls("xmss-mt", first: false) instance whose bottom-level trees are generated on separate modules.
- *Verification is largely unconstrained.* The conformance requirements for verification ask only that an implementation support at least one approved parameter set.

Only the first and the last of these bear on the verifier: it has to support an approved hash function and parameter set, but is otherwise unconstrained, so the constrained device itself is largely unaffected. The remaining restrictions fall on the signer, which in the #gls("ot", first: false) case is the manufacturer, signing either in production or on the release of a new firmware image. A hardware module that holds a non-exportable key and commits its leaf index before releasing a signature is realistic in both of those settings, so the restrictions are implementable and realistic.

The fourth track is not relevant here. #gls("fn-dsa", first: true) is intended to become FIPS 206 and would produce by a wide margin the smallest signatures and public keys of the portfolio, but its specification has not been published. #gls("nist", first: false) reports it as written and awaiting approval @fips-206-status and still lists it as in development in its transition guidance @nist-ir-8547. Without a published specification there is nothing to implement against and no validation vectors to test an implementation with, so #gls("fn-dsa", first: false) is out of scope here and is not carried into the comparison below.

== Selection criteria
Runtime, storage and memory are most constrained on the #gls("ot", first: false) device, which acts as the verifier. The selection criteria therefore focus on the needs of the verifier, since the signer typically has far more resources available.

- *Verifier footprint.* The code size the scheme adds to the boot-chain verifier. It depends above all on whether the scheme needs primitives the boot path does not already contain: SHA-256 is present for image integrity and measured boot regardless of the signature scheme, a number-theoretic transform or multi-precision arithmetic is not. This is the criterion the gap statement above names first and it is the one a crypto-agile architecture is least able to repair later, because the migration mechanism itself must be dimensioned for it.
- *Verifier RAM.* The working memory the full image validation needs. On a constrained device it competes with everything else the boot path holds in memory. Like verification time (see below), it depends strongly on the implementation and is measured in #gls("rq", first: false) 3, so it is a secondary criterion here.
- *Signature and public key size.* The signature is stored next to the image in flash and is read on every boot. The public key, or a hash of it, is stored on the device as the verification root.
- *Maturity of the security assumption.* Whether the scheme reduces to the preimage and second-preimage resistance of a hash function or to a structured lattice assumption. The former has been studied for decades and degrades predictably whilst on the latter parameter choices remain subject to cryptanalytic progress. That progress is ongoing: in 2026 alone, the lattice-based candidate Hawk was withdrawn from #gls("nist", first: false)'s process for additional signatures after a classical key-recovery attack @nist-pqc-dig-sig-round3 @straznickas-weis-hawk. In addition, a quasi-polynomial quantum algorithm for the module lattice problems underlying ML-DSA was published, which by the authors' own statement is not practical for the standardised parameter sets but nevertheless shows ongoing discovery in the field @anthropic-galactic-lattice.
- *Signing-side operational cost.* Whether the scheme requires state to be carried across signing operations and what happens if that state is mismanaged.
- *Verification time.* A secondary criterion. It is the quantity #gls("rq", first: false) 3 measures, so it is used below only qualitatively and never as the deciding argument.

== Comparison
#ref(<tab-scheme-comparison>) collects the schemes above with the parameter sets that are plausible for a constrained bootloader. Sizes are given per parameter set and with the claimed security level named, since they are not comparable otherwise. Because the standards express security in different units, the security column states its unit with every entry:

- *Category.* FIPS 204 and FIPS 205 assign the #gls("nist", first: false) security categories defined in NIST IR 8547 (Section 4, Table 1) @nist-ir-8547. Each category is defined relative to a reference attack on a symmetric primitive, for example Category 1 as hard to break as an exhaustive key search on AES-128, and therefore already accounts for a quantum adversary.
- *Post-quantum bits.* The schemes of SP 800-208 are not assigned categories. Their security is given as the bit strength that remains against a quantum adversary, which for a 256-bit hash output under Grover's algorithm is 128 bit.
- *Classical bits.* The classical schemes offer no security against a quantum adversary at all. Their classical bit strength is given for reference only and is not comparable to the post-quantum figure of the hash-based rows.

The last column names the primitives the verifier needs in addition to the SHA-256 that #gls("mcuboot", first: false) already contains for image integrity, as a qualitative indication of the verifier footprint. Exact verifier code sizes depend more on the implementation chosen than on the scheme itself and are therefore not given here. They are measured on the integrated #gls("mcuboot", first: false) build as part of #gls("rq", first: false) 3.

#figure(
  text(size: 8.5pt)[
    #set par(justify: false)
    #table(
      columns: (1fr, auto, auto, auto, 1fr),
      inset: 4.5pt,
      align: (left, left, right, right, left),
      table.header(
        [*Scheme and parameter set*],
        [*Security*],
        [*Public key*],
        [*Signature*],
        [*Needed beyond SHA-256*],
      ),
      table.cell(colspan: 5, fill: luma(235))[*FIPS 186-5* --- classical, factoring and discrete logarithm @fips-186-5],
      [RSA-2048], [112 classical bits], [256 B], [256 B], [Multi-precision modular exponentiation],
      [ECDSA P-256], [128 classical bits], [64 B], [64 B], [Prime-field and elliptic-curve arithmetic, modular inversion],
      [Ed25519], [128 classical bits], [32 B], [64 B], [Prime-field and elliptic-curve arithmetic, SHA-512],
      table.cell(colspan: 5, fill: luma(235))[*FIPS 204* --- module lattice, stateless @fips-204],
      [ML-DSA-65], [Category 3], [1~952 B], [3~309 B], [Keccak (SHAKE), NTT and polynomial arithmetic],
      [ML-DSA-87], [Category 5], [2~592 B], [4~627 B], [Keccak (SHAKE), NTT and polynomial arithmetic],
      table.cell(colspan: 5, fill: luma(235))[*FIPS 205* --- hash-based, stateless @fips-205],
      [SLH-DSA-SHA2-128s], [Category 1], [32 B], [7~856 B], [None],
      [SLH-DSA-SHA2-256f], [Category 5], [64 B], [49~856 B], [SHA-512],
      table.cell(colspan: 5, fill: luma(235))[*SP 800-208* --- hash-based, stateful. #gls("lms", first: false)/#gls("hss", first: false) in RFC 8554, #gls("xmss", first: false) in RFC 8391 @nist-sp800-208 @rfc-8554 @rfc-8391],
      [`LMS_SHA256_M32_H10` with `LMOTS_SHA256_N32_W8`], [128 post-quantum bits], [56 B], [1~452 B], [None],
      [HSS, two levels, same parameters], [128 post-quantum bits], [60 B], [2~964 B], [None],
      [`XMSS-SHA2_10_256`], [128 post-quantum bits], [68 B], [2~500 B], [None],
    )
  ],
  caption: [Digital signature schemes approved by NIST, with the parameter sets relevant to a constrained bootloader.],
) <tab-scheme-comparison>

=== Choice of parameter sets
The rows in #ref(<tab-scheme-comparison>) are not an enumeration of the standards. FIPS 204 defines three parameter sets, FIPS 205 twelve and SP 800-208 approves a larger family still. Each group is instead reduced to the sets that can decide the selection, on the following grounds.

- *Classical baseline.* All three techniques FIPS 186-5 approves, each at the smallest parameterisation upstream #gls("mcuboot", first: false) offers. The baseline has to be the cheapest classical option, because the figures of #gls("rq", first: false) 3 are reported as the cost of migrating away from it: a larger classical parameter set such as RSA-3072 or P-384 would narrow the gap by inflating the baseline rather than by saying anything about the post-quantum schemes.
- *#gls("ml-dsa", first: false).* ML-DSA-65 and ML-DSA-87 are listed, the two sets of FIPS 204 that #gls("bsi", first: false) recommends @bsi-tr-02102-1. ML-DSA-44 sits at Category 2, which is not recommended for this algorithm.
- *#gls("slh-dsa", first: false).* Two of the twelve sets, chosen to bracket the standard rather than to represent it. SHA2-128s is the smallest signature FIPS 205 can produce at all and needs nothing beyond SHA-256, which makes it the most favourable set the standard offers. SHA2-256f is the largest signature and marks the ceiling. The SHA2 instantiations are preferred over the SHAKE ones because they are the variants that can draw on the SHA-256 already in the boot path, entirely so at Category 1, while the higher categories additionally require SHA-512. A bracket is sufficient because the most favourable set is already decisive, as #ref(<sec-excluded-schemes>) argues.
- *#gls("lms", first: false) and #gls("hss", first: false).* `LMS_SHA256_M32_H10` with `LMOTS_SHA256_N32_W8`. The hash output length fixes the security level, so the remaining parameters trade size against time and capacity rather than margin. $w = 8$ is the largest Winternitz parameter RFC 8554 defines which results in the smallest signature the scheme can produce at a 32-byte hash. This is bought with the longest chains and therefore the slowest verification, which is the trade #gls("rq", first: false) 3 measures. $h = 10$ gives $2^10 = 1024$ signatures under one key, enough for the release history of a long-lived #gls("ot", first: false) device where $h = 5$ gives only 32.
- *Multi-tree instance.* #gls("hss", first: false) is not a separate scheme but an extension of #gls("lms", first: false): it stacks #gls("lms", first: false) trees to raise the signature capacity, at the cost of one further #gls("lms", first: false) signature and public key in every signature. The two-level row uses the same #gls("lms", first: false) parameters at both levels and is the minimal multi-tree configuration, listed to show what that extension costs. Since verifying an #gls("hss", first: false) signature amounts to verifying one #gls("lms", first: false) signature per level, it needs nothing beyond a working #gls("lms", first: false) verifier and is expected to add little implementation effort.
- *#gls("xmss", first: false).* `XMSS-SHA2_10_256` is matched to the #gls("lms", first: false) row in both tree height and hash function, so that the difference between the two rows is attributable to the construction and not to a difference in parameterisation.

== Selected schemes <sec-selected-schemes>
The #gls("poc", first: false) implements #gls("lms", first: false), with #gls("hss", first: false) as its multi-tree extension and ML-DSA-87 as two verification roots from distinct families. The classical schemes of FIPS 186-5 are not candidates, since migrating away from them is the purpose of this work, but all three are measured in #gls("rq", first: false) 3 as the baseline.

#gls("bsi", first: false) recommends using a post-quantum signature only in combination with a classical one @bsi-tr-02102-1. The selection above concerns individual schemes and does not settle whether signatures are combined. The risk a hybrid signature guards against, namely that a post-quantum scheme itself turns out to be weak, can be met either by combining signatures or by replacing and revoking a weakened scheme (#ref(<sec-properties>)). Which of the two this work relies on is a decision of the architecture and is taken in #ref(<adr-signature-combination>).

=== #gls("lms", first: false)/#gls("hss", first: false)
#gls("lms", first: false)/#gls("hss", first: false) is selected on three grounds.

1. The verifier footprint. Verification consists of a hash function applied in a chain and a walk up an authentication path. The only primitive it requires is SHA-256, which the boot path already contains for image integrity. The marginal code cost of the verifier is therefore close to the cost of the Merkle logic alone.
2. The maturity of the assumption. Security reduces to the preimage and second-preimage resistance of the hash function, with no structured algebraic assumption underneath it, and a quantum adversary gains only the quadratic speedup of Grover's algorithm, which the parameter sets already account for.
3. The scheme is the one the ecosystem has converged on for this specific application: it is the subject of the single open pull request against upstream #gls("mcuboot", first: false) @mcuboot-lms-pr, it ships in a production competitor @wolfboot-pq-docs, SP 800-208 approves it with firmware signing as the named motivation @nist-sp800-208 and #gls("bsi", first: false) names the signing of software and firmware updates as the scenario in which a stateful scheme is appropriate @bsi-tr-02102-1.

There are however also downsides to this approach. More concretely, there are three major drawbacks which are accepted and need to be taken into account during implementation:

1. Statefulness: Reusing a one-time key index allows an attacker to combine two signatures into a forgery, so the signer has to guarantee that no index is ever used twice, including across backup restores and parallel signing hosts.
2. Fixed capacity: The signature capacity is fixed at key generation, which is the main reason #gls("hss", first: false) is in scope at all.
3. Tooling reuse: Since tools like `imgtool` used for signing today don't have a notion of a one-time key index more adjustments need to be made than with algorithms bearing no such limitations.

=== #gls("ml-dsa", first: false)
ML-DSA-87 is selected as the second algorithm for four reasons:

1. Stateless: It carries none of the signing-side constraints of #gls("lms", first: false) and shows what the architecture looks like without them. 
2. Comparison available: It belongs to the post-quantum family for which published comparison figures exist @riou-mldsa-benchmarking @ricardini-pq-secure-boot, so the measurements of #gls("rq", first: false) 3 can be related to prior numbers.
3. Lattice based: It belongs to a different family on a different hardness assumption, which is what makes the crypto-agility claim of this work demonstrable: a mechanism that can migrate between a stateful hash-based root and a stateless lattice root spans two distinct families of the portfolio.
4. Parameter set: Of the two listed sets, Category 5 is the end of the range the boot path may be forced to accept after commissioning, so dimensioning against it covers Category 3 as well.

ML-DSA-87 sits at Category 5 while the selected #gls("lms", first: false) parameter set sits at the 128-bit level. The two are therefore not compared at equal security, but each at the end of the range it may be forced to. That asymmetry is itself a result of guidance that confines the lattice family to its upper categories while recommending every hash-based parameter set @bsi-tr-02102-1.

== Excluded schemes <sec-excluded-schemes>
#gls("slh-dsa", first: false) is excluded despite having the strongest assumption argument in the portfolio. It is hash-based and stateless at once. Additionally, at Category 1 its SHA2 instantiation has the same footprint advantage as #gls("lms", first: false) and adds no primitive the boot path does not already contain. However it fails on size and verification time. Its smallest signature is 7856 bytes against 1452 for the selected #gls("lms", first: false) parameter set and it rises to 49856 bytes at the highest security level. This has to be held in flash per image slot and read on every boot. The verification is also substantially heavier, since the hypertree construction that removes the state also multiplies the number of hash invocations.

#gls("xmss", first: false) and #gls("xmss-mt", first: false) are excluded as redundant since both belong to the same stateful hash-based family as #gls("lms", first: false)/#gls("hss", first: false) and therefore share its operational constraints. #ref(<tab-scheme-comparison>) confirms this: with tree height and hash function matched, `XMSS-SHA2_10_256` needs the same single primitive as the #gls("lms", first: false) row and differs from it only by a signature about 1 KB larger, 2500 against 1452 bytes. The construction therefore does not change the picture. Benchmarking both would expand the evaluation matrix without testing a distinct cryptographic paradigm.

= Properties of a crypto-agile boot architecture <sec-properties>
Current migration guidance already assumes crypto agility. The #gls("nsa", first: false) instructs organisations to re-sign software, firmware and update packages with the new algorithms, to install the updates that let systems "recognize future updates signed with the new certificates" and to remove references to old trust anchors @nsa-csa-immediate-actions. It also asks that systems "support cryptographic agility, including sufficient processing power, memory, and capacity for future algorithm updates" @nsa-pqc-press-release. As shown in #ref(<sec-state-of-the-art>), upstream #gls("mcuboot", first: false) provides neither the adoption of a new verification root nor the revocation of an old one, so following the guidance means replacing the bootloader in the field, the one component without a fallback if its update is interrupted, or resorting to the fallback the guidance names itself: a hardware refresh @nsa-csa-immediate-actions.

The December 2026 advisory and the published quantum algorithm against the lattice problems underlying #gls("ml-dsa", first: false) @anthropic-galactic-lattice add an additional angle to this: a device may have to change its verification root not once but several times during its service life, possibly at short notice after a scheme has been weakened. This section answers #gls("rq", first: false) 1 by deriving the properties a secure boot architecture must provide to make that possible. Each property serves as the specification for the architecture in #ref(<architecture>). The verification criteria for the #gls("poc", first: false) are derived from them in #ref(<requirements-verification>).

== Assumptions
The properties are derived under the following assumptions about the device, the signer and the attacker. They describe the environment the architecture has to work in.

- *Write protection.* The device can protect code and state of the boot chain against writes by the application, while the boot chain itself can still write its own regions.
- *Protected storage.* The device offers a small amount of storage that cannot be reset, such as one-time programmable fuses or a monotonic counter. Where it is missing, the revocation property below can only be approximated.
- *Service life.* The device remains in operation for 10 to 20 years, as established in the project plan, and is updated in the field without physical access.
- *Signer.* Images are signed by the manufacturer in accordance with the requirements of the specific signature algorithm. The signer is trusted.
- *Attacker.* The attacker can deliver arbitrary images to the update mechanism and replay any image that was valid at some earlier point. The attacker cannot bypass the write protection or reset the protected storage. Once a signature scheme or hash function is broken, the attacker can forge signatures under every root that depends on it.
- *Out of scope.* Side-channel and fault-injection attacks on the verifier, the confidentiality of images and the update transport are not considered. Neither are devices that miss migrations over an extended period: such a device carries other unpatched vulnerabilities as well and is recovered through on-site service access.

== Properties
#property([Multiple verification roots], <prop-multiple-roots>) The boot chain must be able to hold more than one verification root at a time, each bound to its signature scheme, and select the root to verify an image against at runtime rather than through a build-time option. Without this property a change of scheme would have to replace the verifier and re-sign every image in a single step.

#property([Authenticated root transition], <prop-root-transition>) A new verification root may only be adopted if a root that is trusted at that moment authorises it. No unauthorised path, such as a debug interface or an unsigned configuration field, may add a root. This is the mechanism by which a device can "recognize future updates signed with the new certificates" @nsa-csa-immediate-actions. The rationale is that otherwise an attacker would be able to just inject any root of their choosing.

#property([Irreversible revocation], <prop-revocation>) Retiring a verification root must be a one-way operation recorded in protected storage. After revocation, no image signed under that root is accepted, including images that were valid before. Additionally the revoked root cannot be adopted again. The same applies to the code of the boot chain: a previous version that still trusts a revoked root must not run again. This corresponds to the instruction to remove references to old trust anchors @nsa-csa-immediate-actions. The reason for this is to prevent an attacker from using an old scheme to forge valid updates, a so-called downgrade attack.

#property([Safe transition], <prop-safe-transition>) Every change to the set of trusted roots or to the verifier code must be atomic with respect to power loss. After an interruption at any point, the device ends up in either the old or the new state and in both it can boot an image that is valid in that state. In particular, a root must not be revoked before an image signed under its successor is installed. Code must be activated exactly as it was verified, with no opportunity for other code to modify it in between. And new verifier code that turns out not to work must not leave the device unable to boot. This means the previous state has to remain available until the new one has proven itself. The underlying reason is that a device left unable to boot needs physical intervention by the manufacturer or in the worst case cannot be recovered at all.

#property([Replaceable cryptography], <prop-replaceable-crypto>) A root of a new scheme is of no use without code to verify it. Every cryptographic primitive the boot chain depends on must therefore be replaceable in the field, including the hash function that computes the image digest, and its replacement must satisfy @prop-root-transition to @prop-safe-transition. Otherwise migration is limited to the schemes known at commissioning and a break of the hash function cannot be answered at all. This addresses the call for "capacity for future algorithm updates" @nsa-pqc-press-release. The property holds without exception, including the code that runs first after every reset and that cannot itself be replaced in the field without risking the device. A primitive in such code binds the device to it for its entire service life. A fixed stage that verifies the next one with a hash-based signature, for example, would bind the device permanently to that hash function. The same applies to the signature verification in the immutable boot ROM many microcontrollers offer, so it cannot be relied on as the root of trust.

#property([Bounded cost], <prop-bounded-cost>) The flash, #gls("ram", first: false) and boot-time overhead of the agility mechanism, separate from that of the signature schemes, must be bounded and known at commissioning, since neither the flash reserved for the boot chain nor the protected storage can be enlarged later. This includes the protected storage consumed per transition: if each revocation consumes fuses, their number bounds the number of migrations over the service life. 

#figure(
  text(size: 8.5pt)[
    #set par(justify: false)
    #table(
      columns: (auto, 1fr, 1fr),
      inset: 4.5pt,
      align: left,
      table.header([*ID*], [*Property*], [*Primary motivation*]),
      [@prop-multiple-roots], [Multiple verification roots, selected at runtime], [Changing scheme without replacing the verifier and re-signing every image in a single step],
      [@prop-root-transition], [Root transition authorised by a trusted root], [Preventing an attacker from injecting a root of their own choosing],
      [@prop-revocation], [Irreversible revocation, including replayed images and boot chain code], [Removing old trust anchors, preventing downgrade to a broken root],
      [@prop-safe-transition], [Power-fail-safe transition, activation as verified, fallback for faulty verifier code], [No broken field devices due to updates],
      [@prop-replaceable-crypto], [Every cryptographic primitive replaceable, including the hash function and code that runs first after reset], [Capacity for future algorithms, no primitive bound to the device for its service life],
      [@prop-bounded-cost], [Bounded and measured cost], [Fixed resources at commissioning],
    )
  ],
  caption: [Properties a crypto-agile boot architecture has to provide.],
) <tab-properties>
