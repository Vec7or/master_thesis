#import "../dependencies/glossarium-0.5.10/glossarium.typ": gls, glspl

= Overview
This prestudy answers #gls("rq", first: false) 1 of the task, which asks which properties a firmware secure boot architecture must provide to allow the verification root to be migrated after deployment on a long-lived constrained device. In doing so it also prepares the two remaining #glspl("rq", first: false): it establishes against which state of the art the architecture of #gls("rq", first: false) 2 has to be built, and it selects the post-quantum signature schemes whose cost is measured in #gls("rq", first: false) 3.

The chapter is structured in three steps:
- The first part reviews the state of the art. From this the gap this work addresses is stated.
- The second part selects the signature schemes to be examined.
- The third part derives the list of properties a crypto-agile boot architecture has to provide, which serves as the specification against which the #gls("poc", first: false) is designed in #ref(<architecture>) and verified later.

= State of the art

== Post-quantum support in upstream MCUboot
Upstream #gls("mcuboot", first: false) acknowledges the problem but has not resolved it. A discussion thread on post-quantum support has been open since 2021 and still sees activity, yet no maintainer has committed to a roadmap @mcuboot-pqc-discussion. The only concrete contribution is a single pull request adding #gls("lms", first: true) verification, which has been open since June 2026 @mcuboot-lms-pr.

The narrow scope of that pull request reflects the crypto backend beneath it. The PSA driver layer MCUboot builds against exposes only a limited subset of #gls("ml-dsa", first: true): experimental, restricted to ML-DSA-87 and not yet reachable from applications. #gls("lms", first: false) is likewise available in a single parameter set, and it is that parameter set the pull request adopts @tf-psa-crypto.

Independent of which schemes the backend offers, upstream #gls("mcuboot", first: false) fixes the verification root when the bootloader is built. The signature type is a compile-time option, and a build that selects more than one is rejected with the error "Only a single signature type is supported!" @mcuboot-image-validate. Neither the design documentation nor the image validation code provides a mechanism for revoking a key or for changing the signature type of a deployed device @mcuboot-design. Changing the verification algorithm therefore means replacing the bootloader itself, which on a device whose boot stage is immutable is not possible.

== Vendor ports and competing bootloaders
Outside the upstream project, parts of the problem are solved in ways that do not transfer. The Renesas RA vendor port of #gls("mcuboot", first: false) documents verification with ML-DSA-44, ML-DSA-65 and ML-DSA-87 over Mbed TLS @renesas-fsp-mcuboot. The parameter coverage therefore exceeds what the upstream backend offers, which places the support in a vendor-maintained #gls("sdk", first: true) rather than upstream. The competing bootloader wolfBoot supports #gls("ml-dsa", first: false), #gls("lms", first: false)/#gls("hss", first: true) and #gls("xmss", first: true), as well as a hybrid mode in which a classical and a post-quantum signature are verified sequentially @wolfboot-pq-docs, with published verification figures for a Cortex-M7 class device @wolfboot-imx95. That hybrid mode is instructive, because it demonstrates the limitation this work targets: it fixes both algorithms at manufacturing time and therefore hardens a device against the arrival of quantum computers only if the correct pair was chosen before shipping. It does not allow the verification root of an already deployed device to be migrated.

== Published cost measurements
The cost of post-quantum signatures on constrained hardware is likewise partly known. Algorithm-level benchmarks for #gls("ml-dsa", first: false) exist for the Cortex-M33 class @riou-mldsa-benchmarking. Additionally a short paper reports secure boot measurements showing that software-only ML-DSA-87 verification is over 10 times slower than hardware-accelerated #gls("ecdsa", first: true) @ricardini-pq-secure-boot, and the effect of post-quantum signatures on #gls("suit", first: true) based updates for constrained devices was examined on a different operating system and update stack as early as 2021 @banegas-pq-suit.

== Resulting gap
Two things have been identified that are missing. First, a measurement of these costs inside the MCUboot boot path itself. The immutable footprint of the verification code as well as the RAM consumption of the full image validation routine. Second, an architecture that keeps the verification root migratable after deployment.

= Signature Scheme Selection
This part answers the second preparatory question of the chapter: which post-quantum signature schemes the #gls("poc", first: false) should implement and measure. The selection is made against standardised specifications, not against the research literature. The schemes that have been standardised have been thoroughly tested and are therefore fit to be used in a device with an extended lifetime.

== The #gls("nist", first: true) portfolio
#gls("nist", first: false) is the standards body of the United States and runs the standardisation process that produced the #gls("pqc", first: false) portfolio. Its publications are the de facto reference for cryptographic standardisation. This work therefore takes them as the authority on which schemes count as standardised. The portfolio has a classical half and a post-quantum half, and for the migration this work plans to enable we need both parts. FIPS 186-5, the most recent standard of the classical half approves three signature techniques: #gls("rsa", first: true), #gls("ecdsa", first: false) and #gls("eddsa", first: true) @fips-186-5. These are the schemes upstream #gls("mcuboot", first: false) implements today, so this standard defines the baseline against which the cost figures of #gls("rq", first: false) 3 are reported and the verification root the architecture of #gls("rq", first: false) 2 has to be able to migrate away from. All three approved techniques rest on the hardness of integer factorisation or of the discrete logarithm, and are therefore broken by #gls("shor", first: true).

On the post-quantum side, four standardisation tracks exist, three of which are relevant here. #gls("ml-dsa", first: false) is specified in FIPS 204 and is the general-purpose recommendation. It is a module-lattice scheme, stateless, with no constraint on the number of signatures a key may produce @fips-204. #gls("slh-dsa", first: true) is specified in FIPS 205 and is positioned as the conservative alternative, a hash-based construction that is likewise stateless and whose security rests on the properties of its hash function @fips-205. #gls("fn-dsa", first: true) is intended to become FIPS 206 and would produce by a wide margin the smallest signatures and public keys of the portfolio, but its specification has not been published. #gls("nist", first: false) reports it as written and awaiting approval @fips-206-status. Without a published specification there is nothing to implement against and no validation vectors to test an implementation with, so #gls("fn-dsa", first: false) is out of scope here and is not carried into the comparison below.

The fourth track is older and approved under conditions. SP 800-208 approves the stateful hash-based schemes #gls("lms", first: false) and #gls("hss", first: false), specified in RFC 8554 @rfc-8554, as well as #gls("xmss", first: false) and #gls("xmss-mt", first: true), specified in RFC 8391 @rfc-8391. This was done ahead of the FIPS portfolio and with the restrictions attached @nist-sp800-208:

- *Hash functions and parameter sets.* Only certain hash functions and parameter sets are approved.
- *Hardware module for key generation and signing.* Implementations of key generation and signing may only be validated for use inside hardware cryptographic modules.
- *No export of private keying material.* The module must not allow private keying material to be exported, not even in encrypted form.
- *State committed before the signature is released.* On accepting a signing request the module must increment the leaf index of the private key, $q$ in #gls("lms", first: false) and `idx` in #gls("xmss", first: false), and write the incremented value to non-volatile storage before it releases a signature or accepts a further request.
- *Redundancy through multiple trees rather than copies.* Because private keys cannot be copied, tolerating the failure of a signing module requires either several independent keys that verifiers all accept, or one #gls("hss", first: false) or #gls("xmss-mt", first: false) instance whose bottom-level trees are generated on separate modules.
- *Verification is unconstrained.* The conformance requirements for verification ask only that an implementation support at least one approved parameter set. So verification is largely unconstrained.

Only the last of these bears on the verifier, so the constrained device itself is largely unaffected by them. The remaining restrictions fall on the signer, which in the #gls("ot", first: false) case is the manufacturer, signing either in production or on the release of a new firmware image. A hardware module that holds a non-exportable key and commits its leaf index before releasing a signature is realistic in both of those settings, so the restrictions are implementable and realistic.

== Selection criteria
Most limitations regarding runtime as well as storage and security are present on the #gls("ot", first: false)-device (the verifier). Therefore the selection criteria focus on the needs of the verifier since the signer typically has a lot more resources available.

- *Verifier footprint.* The code size the scheme adds to the boot-chain verifier. It depends above all on whether the scheme needs primitives the boot path does not already contain: SHA-256 is present for image integrity and measured boot regardless of the signature scheme, a number-theoretic transform or multi-precision arithmetic is not. This is the criterion the gap statement above names first, and it is the one a crypto-agile architecture is least able to repair later, because the migration mechanism itself must be dimensioned for it.
- *Verifier RAM.* The working memory the full image validation needs. On a constrained device it competes with everything else the boot path holds in memory. Like verification time it depends strongly on the implementation and is measured in #gls("rq", first: false) 3, so it is a secondary criterion here.
- *Signature and public key size.* The signature is stored next to the image in flash and is read on every boot. The public key, or a hash of it is stored in the root of trust.
- *Maturity of the security assumption.* Whether the scheme reduces to the preimage and second-preimage resistance of a hash function or to a structured lattice assumption. The former has been studied for decades and degrades predictably whilst on the latter parameter choices remain subject to cryptanalytic progress. That progress is ongoing: in 2026 alone, the lattice-based candidate Hawk was withdrawn from #gls("nist", first: false)'s process for additional signatures after a classical key-recovery attack @nist-pqc-dig-sig-round3 @anthropic-galactic-lattice, and a quasi-polynomial quantum algorithm for the module lattice problems underlying ML-DSA was published, which by the authors own statement is not practical for the standardised parameter sets but nevertheless shows ongoing discovery in the field @anthropic-galactic-lattice.
- *Signing-side operational cost.* Whether the scheme requires state to be carried across signing operations, and what happens if that state is mismanaged.
- *Backend reachability.* Whether the scheme is reachable from #gls("mcuboot", first: false) through the crypto backends it builds against, which as shown above is the constraint that has so far limited upstream support @tf-psa-crypto.
- *Verification time.* A secondary criterion. It is the quantity #gls("rq", first: false) 3 measures, and the figures published so far cover #gls("ml-dsa", first: false) only, so it is used below only qualitatively and never as the deciding argument.

== Comparison
#ref(<tab-scheme-comparison>) collects the schemes above with the parameter sets that are plausible for a constrained bootloader. Sizes are given per parameter set and with the claimed security category named, since they are not comparable otherwise. The security categories are defined by #gls("nist", first: false) in NIST IR 8547 (Section 4, Table 1) @nist-ir-8547. The hash-based schemes of SP 800-208 are not assigned NIST security categories, so their design security category is given instead. The classical rows state classical security only: a security of 128 bit there is not comparable to the same figure for a hash-based scheme, because it does not survive a quantum adversary at all.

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
      [RSA-2048], [112 bit, classical], [256 B], [256 B], [Multi-precision modular exponentiation],
      [ECDSA P-256], [128 bit, classical], [64 B], [64 B], [Prime-field and elliptic-curve arithmetic, modular inversion],
      [Ed25519], [128 bit, classical], [32 B], [64 B], [Prime-field and elliptic-curve arithmetic, SHA-512],
      table.cell(colspan: 5, fill: luma(235))[*FIPS 204* --- module lattice, stateless @fips-204],
      [ML-DSA-65], [Category 3], [1~952 B], [3~309 B], [Keccak (SHAKE), NTT and polynomial arithmetic],
      [ML-DSA-87], [Category 5], [2~592 B], [4~627 B], [Keccak (SHAKE), NTT and polynomial arithmetic],
      table.cell(colspan: 5, fill: luma(235))[*FIPS 205* --- hash-based, stateless @fips-205],
      [SLH-DSA-SHA2-128s], [Category 1], [32 B], [7~856 B], [None],
      [SLH-DSA-SHA2-256f], [Category 5], [64 B], [49~856 B], [SHA-512],
      table.cell(colspan: 5, fill: luma(235))[*SP 800-208* --- hash-based, stateful. #gls("lms", first: false)/#gls("hss", first: false) in RFC 8554, #gls("xmss", first: false) in RFC 8391 @nist-sp800-208 @rfc-8554 @rfc-8391],
      [`LMS_SHA256_M32_H10` with `LMOTS_SHA256_N32_W8`], [128 bit], [56 B], [1~452 B], [None],
      [HSS, two levels, same parameters], [128 bit], [60 B], [2~964 B], [None],
      [`XMSS-SHA2_10_256`], [128 bit], [68 B], [2~500 B], [None],
    )
  ],
  caption: [Digital signature schemes approved by NIST, with the parameter sets relevant to a constrained bootloader.],
) <tab-scheme-comparison>

=== Choice of parameter sets
The rows in #ref(<tab-scheme-comparison>) are not an enumeration of the standards. FIPS 204 defines three parameter sets, FIPS 205 twelve, and SP 800-208 approves a larger family still. Each group is instead reduced to the sets that can decide the selection, on the following grounds.

- *Classical baseline.* All three techniques FIPS 186-5 approves, each at the smallest parameterisation upstream #gls("mcuboot", first: false) offers. The baseline has to be the cheapest classical option, because the figures of #gls("rq", first: false) 3 are reported as the cost of migrating away from it: a larger classical parameter set such as RSA-3072 or P-384 would narrow the gap by inflating the baseline rather than by saying anything about the post-quantum schemes.
- *#gls("ml-dsa", first: false).* ML-DSA-65 and ML-DSA-87 are listed, the two sets of FIPS 204 that #gls("bsi", first: true) recommends @bsi-tr-02102-1. ML-DSA-44 sits at Category 2, which is not recommended for this algorithm.
- *#gls("slh-dsa", first: false).* Two of the twelve sets, chosen to bracket the standard rather than to represent it. SHA2-128s is the smallest signature FIPS 205 can produce at all and needs nothing beyond SHA-256, which makes it the most favourable set the standard offers. SHA2-256f is the largest signature and marks the ceiling. The SHA2 instantiations are preferred over the SHAKE ones because they are the variants that can draw on the SHA-256 already in the boot path. A bracket is sufficient because the most favourable set is already decisive, as #ref(<sec-excluded-schemes>) argues.
- *#gls("lms", first: false) and #gls("hss", first: false).* `LMS_SHA256_M32_H10` with `LMOTS_SHA256_N32_W8`. The hash output length fixes the security level, so the remaining parameters trade size against time and capacity rather than margin. $w = 8$ is the largest Winternitz parameter RFC 8554 defines which results in the smallest signature the scheme can produce at a 32-byte hash. This is bought with the longest chains and therefore the slowest verification, which is the trade #gls("rq", first: false) 3 measures. $h = 10$ gives $2^10 = 1024$ signatures under one key, enough for the release history of a long-lived #gls("ot", first: false) device where $h = 5$ gives only 32.
- *Multi-tree instance.* #gls("hss", first: false) is not a separate scheme but an extension of #gls("lms", first: false): it stacks #gls("lms", first: false) trees to raise the signature capacity, at the cost of one further #gls("lms", first: false) signature and public key in every signature. The two-level row uses the same #gls("lms", first: false) parameters at both levels and is the minimal multi-tree configuration, listed to show what that extension costs.
- *#gls("xmss", first: false).* `XMSS-SHA2_10_256` is matched to the #gls("lms", first: false) row in both tree height and hash function, so that the difference between the two rows is attributable to the construction and not to a difference in parameterisation.

== Selected schemes
The #gls("poc", first: false) implements #gls("lms", first: false), with #gls("hss", first: false) as its multi-tree extension, as the primary verification root and ML-DSA-87 as a lattice comparison algorithm. The classical schemes of FIPS 186-5 are not candidates, since migrating away from them is the purpose of this work, but all three are measured in #gls("rq", first: false) 3 as the baseline.

=== #gls("lms", first: false)/#gls("hss", first: false)
#gls("lms", first: false)/#gls("hss", first: false) is selected on three grounds.

1. The immutable verifier footprint. Verification consists of a hash function applied in a chain and a walk up an authentication path, and the only primitive it requires is SHA-256, which the boot path already contains for image integrity. The marginal code cost of the verifier is therefore close to the cost of the Merkle logic alone.
2. The maturity of the assumption. Security reduces to the preimage and collision resistance of the hash function, with no structured algebraic assumption underneath it, and a quantum adversary gains only the quadratic speedup of Grover's algorithm, which the parameter sets already account for.
3. The scheme is the one the ecosystem has converged on for this specific application: it is the subject of the single open pull request against upstream #gls("mcuboot", first: false) @mcuboot-lms-pr, it ships in a production competitor @wolfboot-pq-docs, SP 800-208 approves it with firmware signing as the named motivation @nist-sp800-208 and #gls("bsi", first: false) names the signing of software and firmware updates as the scenario in which a stateful scheme is appropriate @bsi-tr-02102-1.

There are however also downsides to this approach. More concrete there are three major drawbacks which are accepted and need to be taken into account during implementation:

1. Statefulness: Reusing a one-time key index allows an attacker to combine two signatures into a forgery, so the signer has to guarantee that no index is ever used twice, including across backup restores and parallel signing hosts.
2. Fixed capacity: The signature capacity is fixed at key generation, which is the main reason #gls("hss", first: false) is in scope at all.
3. Tooling reuse: Since tools like `imgtool` used for signing today don't have a notion of a one-time key index more adjustments need to be made as with algorithms bearing no such limitations.

=== #gls("ml-dsa", first: false)
ML-DSA-87 is selected as the second algorithm for four reasons:

1. Stateless: It carries none of the signing-side constraints of #gls("lms", first: false) and shows what the architecture looks like without them. 
2. Comparison available: It belongs to the post-quantum family for which published comparison figures exist @riou-mldsa-benchmarking @ricardini-pq-secure-boot, so the measurements of #gls("rq", first: false) 3 can be related to prior numbers.
3. Lattice based: It belongs to a different family on a different hardness assumption, which is what makes the crypto-agility claim of this work demonstrable: a mechanism that can migrate between a stateful hash-based root and a stateless lattice root has been shown to span the portfolio.
4. Parameter set: Of the two listed sets, Category 5 is the end of the range the boot path may be forced to accept after commissioning, so dimensioning against it covers Category 3 as well. It is also the only #gls("ml-dsa", first: false) parameter set the backend #gls("mcuboot", first: false) builds against exposes @tf-psa-crypto, so no separate implementation is required.

ML-DSA-87 sits at Category 5 while the selected #gls("lms", first: false) parameter set sits at the 128-bit level. The two are therefore not compared at equal security, but each at the end of the range it may be forced to. That asymmetry is itself a result of guidance that confines the lattice family to its upper categories while recommending every hash-based parameter set @bsi-tr-02102-1. This is probably done because of active cryptoanalysis lowering the margin of the lattice assumptions @straznickas-weis-hawk @anthropic-galactic-lattice.

== Excluded schemes <sec-excluded-schemes>
#gls("slh-dsa", first: false) is excluded despite having the strongest assumption argument in the portfolio. It is hash-based and stateless at once. Additionally it has the footprint advantage of the SHA2 instantiations, where it too adds no primitive the boot path does not already contain. However it fails on size and verification time. Its smallest signature is 7856 bytes against 1452 for the selected #gls("lms", first: false) parameter set and it rises to 49856 bytes at the highest security level. This has to be held in flash per image slot and read on every boot. The verification is also substantially heavier, since the hypertree construction that removes the state also multiplies the number of hash invocations.

#gls("xmss", first: false) and #gls("xmss-mt", first: false) are excluded as redundant since both belong to the same stateful hash-based family as #gls("lms", first: false)/#gls("hss", first: false) and therefore share its operational constraints. #ref(<tab-scheme-comparison>) confirms this: with tree height and hash function matched, `XMSS-SHA2_10_256` needs the same single primitive as the #gls("lms", first: false) row and differs from it only by a signature about 1 KB larger, 2500 against 1452 bytes. The construction therefore does not change the picture. Benchmarking both would expand the evaluation matrix without testing a distinct cryptographic paradigm. Instead, ML-DSA-87 was selected to represent stateless lattice-based signatures.

= Crypto-agile boot architecture
That FIPS 206 is written but not approved is itself an argument for the crypto-agile architecture #gls("rq", first: false) 2 asks for. The portfolio a device must verify against is not closed at the time the device is commissioned, and a scheme that is unavailable today may well be the preferred one inside the service life of the hardware. The capacity to adopt a verification root that does not yet exist is therefore a requirement rather than a convenience.

Current migration guidance already assumes this capability. The #gls("nsa", first: false) instructs organisations to re-sign software, firmware and update packages with the new algorithms, to install the updates that let systems "recognize future updates signed with the new certificates", and to remove references to old trust anchors @nsa-csa-immediate-actions. It also asks that systems "support cryptographic agility, including sufficient processing power, memory, and capacity for future algorithm updates" @nsa-pqc-press-release. As shown in the state of the art, upstream #gls("mcuboot", first: false) provides neither the adoption of a new trust anchor nor the revocation of an old one, so on a device with an immutable boot stage the guidance leads straight to the fallback it names itself: a hardware refresh @nsa-csa-immediate-actions.

#text(fill: rgb("#cc0000"), size: 24pt)[ToDo!!]
