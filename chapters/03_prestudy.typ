#import "@preview/glossarium:0.5.10": gls, glspl

// A failure mode FM<n> of the failure mode analysis. @fm-... renders as "FM<n>".
#let fm(label) = [#counter("fm").step()#metadata((kind: "fm"))#label FM#context counter("fm").display()]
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
Outside the upstream project, parts of the problem are solved in ways that do not transfer. The Renesas RA vendor port of #gls("mcuboot", first: false) documents verification with ML-DSA-44, ML-DSA-65 and ML-DSA-87 over Mbed TLS @renesas-fsp-mcuboot. The parameter coverage thus exceeds what the upstream backend offers, but the support is maintained in a vendor-specific #gls("sdk", first: true) rather than upstream and does not carry over to other platforms. The competing bootloader wolfBoot supports #gls("ml-dsa", first: false), #gls("lms", first: false)/#gls("hss", first: true) and #gls("xmss", first: true), as well as a hybrid mode in which a classical and a post-quantum signature are verified sequentially @wolfboot-pq-docs, with published verification figures for a Cortex-M7 class device @wolfboot-imx95. That hybrid mode is instructive, because it demonstrates the limitation this work targets: it fixes both algorithms at manufacturing time and therefore hardens a device against the arrival of quantum computers only if the correct pair was chosen before shipping. It does not allow the verification root of an already deployed device to be migrated. Immutable first stages show the same limitation. The nRF Secure Immutable Bootloader verifies the next stage with a fixed algorithm and can permanently invalidate compromised keys, but only within this algorithm @nordic-nsib. In Trusted Firmware-M, a ROM stage pins a second stage by its hash in #gls("otp", first: false), which then verifies the next stage with the post-quantum scheme #gls("lms", first: false). The scheme is therefore fixed for the service life of the device @tfm-bl1.

== Root migration in other systems <sec-root-migration>
Since no variant of #gls("mcuboot", first: false) can migrate its verification root, the question is how systems outside constrained bootloaders handle it. Several of them already rotate or revoke verification roots after deployment, but none carries over unchanged.

*UEFI Secure Boot* keeps trusted and forbidden entries in the databases db and dbx, which only change under a key the firmware already trusts @ms-secure-boot-keys. Keys can thus be added and revoked in the field, but only for the algorithms the firmware implements. A new algorithm needs new firmware.

*Android Verified Boot* rejects images whose rollback index is below the one kept in tamper-evident storage @avb-readme. Key rotation is left to the bootloader or an optional extension. Adding an algorithm requires a new version of the verification library that the bootloader embeds @avb-readme.

*TUF* signs its root with a threshold of several keys, so an attacker who compromises fewer keys than the threshold cannot compromise clients. A new root must be signed by a threshold of both the old and the new root keys, which lets the remaining key holders revoke compromised keys through a normal rotation @tuf-spec. A client that missed several rotations follows them one by one and checks each root against its predecessor. What carries over to a boot chain is this chain of rotations, in which each new root is authorised by the one already trusted.

== Published cost measurements
The cost of post-quantum signatures on constrained hardware is likewise partly known. Algorithm-level benchmarks for #gls("ml-dsa", first: false) exist for the Cortex-M33 class @riou-mldsa-benchmarking. Additionally a short paper reports secure boot measurements showing that software-only ML-DSA-87 verification is over 10 times slower than hardware-accelerated #gls("ecdsa", first: true) @ricardini-pq-secure-boot. The effect of post-quantum signatures on #gls("suit", first: true) based updates for constrained devices was examined on a different operating system and update stack as early as 2021 @banegas-pq-suit.

== Resulting gap
Two things have been identified that are missing.

The first is an architecture that keeps the verification root migratable after deployment (#gls("rq", first: false) 2). The verification root and its algorithm are fixed when #gls("mcuboot", first: false) is built and cannot be replaced afterwards.

The second is a measurement of the cost inside the #gls("mcuboot", first: false) boot path itself (#gls("rq", first: false) 3). The existing secure boot measurements cover only ML-DSA-87 in a proprietary boot chain and do not report the flash footprint @ricardini-pq-secure-boot. This work measures the flash footprint of the verification code, the #gls("ram", first: false) consumption of the full image validation routine and the verification time for each selected scheme.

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

- *Verifier footprint.* The code size the scheme adds to the boot-chain verifier. It depends above all on whether the scheme needs primitives the boot path does not already contain: SHA-256 is present for image integrity and measured boot regardless of the signature scheme, a number-theoretic transform or multi-precision arithmetic is not. This is the cost the gap statement above names first and it is the one a crypto-agile architecture is least able to repair later, because the migration mechanism itself must be dimensioned for it.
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
2. Fixed capacity: The signature capacity is fixed at key generation, which is the main reason #gls("hss", first: false) is in scope at all. A key that has used up its signatures forces a migration to a new verification root.
3. Tooling reuse: Since tools like `imgtool` used for signing today don't have a notion of a one-time key index more adjustments need to be made than with algorithms bearing no such limitations.

=== #gls("ml-dsa", first: false)
ML-DSA-87 is selected as the second algorithm for four reasons:

1. Stateless: It carries none of the signing-side constraints of #gls("lms", first: false) and shows what the architecture looks like without them. 
2. Comparison available: It belongs to the post-quantum family for which published comparison figures exist @riou-mldsa-benchmarking @ricardini-pq-secure-boot, so the measurements of #gls("rq", first: false) 3 can be related to prior numbers.
3. Lattice based: It belongs to a different family on a different hardness assumption, which is what makes the crypto-agility claim of this work demonstrable: a mechanism that can migrate between a stateful hash-based root and a stateless lattice root spans two distinct families of the portfolio.
4. Parameter set: ML-DSA-87 is the only parameter set the crypto backend of upstream #gls("mcuboot", first: false) offers @tf-psa-crypto. Of the two sets #gls("bsi", first: false) recommends, it is also the larger one, so a boot path dimensioned for it accommodates ML-DSA-65 as well.

ML-DSA-87 sits at Category 5 while the selected #gls("lms", first: false) parameter set sits at the 128-bit level. The two are therefore not compared at equal security. This asymmetry follows from the guidance, which confines the lattice family to its upper categories while recommending every hash-based parameter set @bsi-tr-02102-1.

== Excluded schemes <sec-excluded-schemes>
#gls("slh-dsa", first: false) is excluded despite having the strongest assumption argument in the portfolio. It is hash-based and stateless at once. Additionally, at Category 1 its SHA2 instantiation has the same footprint advantage as #gls("lms", first: false) and adds no primitive the boot path does not already contain. However it fails on size and verification time. Its smallest signature is 7856 bytes against 1452 for the selected #gls("lms", first: false) parameter set and it rises to 49856 bytes at the highest security level. This has to be held in flash per image slot and read on every boot. The verification is also substantially heavier, since the hypertree construction that removes the state also multiplies the number of hash invocations.

#gls("xmss", first: false) and #gls("xmss-mt", first: false) are excluded as redundant since both belong to the same stateful hash-based family as #gls("lms", first: false)/#gls("hss", first: false) and therefore share its operational constraints. #ref(<tab-scheme-comparison>) confirms this: with tree height and hash function matched, `XMSS-SHA2_10_256` needs the same single primitive as the #gls("lms", first: false) row and differs from it only by a signature about 1 KB larger, 2500 against 1452 bytes. The construction therefore does not change the picture. Benchmarking both would expand the evaluation matrix without testing a distinct cryptographic paradigm.

= Properties of a crypto-agile boot architecture <sec-properties>
This section answers #gls("rq", first: false) 1. It derives the properties a crypto-agile boot architecture must provide from how a conventional secure boot chain fails when its verification root has to be migrated. The properties serve as the specification for the architecture in #ref(<architecture>). The verification criteria for the #gls("poc", first: false) are derived from them in #ref(<requirements-verification>).

== Assumptions
The analysis follows the project scope (@sec-project-scope). In addition, side-channel and fault-injection attacks on the verifier and exploitable defects in its implementation, such as parser bugs, are excluded. They concern the implementation rather than the architecture and evaluating them is not feasible within the time frame of the project.

- *Service life.* The device remains in operation for the service life established in the initial situation (@sec-initial-situation) and is updated in the field without physical access.
- *Signer.* Images are signed by the manufacturer in accordance with the requirements of the specific signature algorithm. The signer is trusted.
- *Attacker.* The attacker can deliver arbitrary images to the update mechanism and replay any image that was valid at some earlier point. The attacker can also run code as the application, for example by exploiting a vulnerability in it, with all the access the platform grants the application. Once a signature scheme or hash function is broken, the attacker can forge signatures under every root that depends on it.

== Failure mode analysis <sec-fmea>
The properties are derived with a failure mode and effects analysis (FMEA). For each function of a system, an FMEA asks how the function can fail, what causes the failure and what its effect is. FMEA originates in reliability engineering. As proposed by Schmittner et al. @schmittner-fmvea, it is extended by attacks as further causes of failure modes next to accidental ones such as power loss. Their method rates attacks by an attack probability, whereas the ratings here follow the classic FMEA.

=== Object and procedure
The object of the analysis is a conventional secure boot chain as found in upstream #gls("mcuboot", first: false) in its default configuration (@sec-state-of-the-art): a bootloader whose verification root, verifier and hash function are fixed at build time verifies the application on every boot. It is analysed over the service life of the device, during which its root has to be replaced at least once. The analysis deliberately starts from this baseline and not from the architecture of #ref(<architecture>). A crypto-agile device needs six functions from its boot chain over the service life. A function the baseline lacks is a failure mode in its own right:

+ Verify an image before it is started.
+ Adopt a new verification root.
+ Revoke an old verification root.
+ Replace the cryptographic code, i.e. verifier and hash function.
+ Activate updated boot chain code.
+ Provide the resources for all of the above.

For a function the baseline lacks, the analysis also considers a straightforward addition of that function to the baseline. Such an addition brings failure modes of its own, which the analysis includes. Activating application images is not such a gap: the baseline already swaps them in a power-fail safe way and verifies them before they are started. Function 5 therefore only concerns the boot chain, which the baseline cannot update.

The analysis proceeds in four steps:

+ *Identify failure modes.* For each function, the ways it can fail are listed together with their causes. They are identified from the author's experience with embedded boot chains and from known attacks on secure boot, such as rollback to older images. They are then checked for completeness against the threats of the IETF SUIT information model @rfc-9124 (@sec-fmea-completeness).
+ *Rate.* Each failure mode is rated for severity (S), occurrence (O) and detection (D) on the scales of @tab-fmea-scales.
+ *Prioritise.* A failure mode requires a measure if its severity is 5, if its severity is 4 and both occurrence and detection are at least 3 or if its severity is at most 3 and both occurrence and detection are at least 4. Severity 5 decides on its own, since such an effect is not acceptable however rare or detectable it is. If no property can remove a failure mode, it is recorded as a residual risk.
+ *Derive properties.* The required measures are stated solution-neutrally and grouped into the properties of @sec-properties. @tab-properties lists the failure modes each property addresses.

#figure(
  text(size: 8.5pt)[
    #set par(justify: false)
    #table(
      columns: (auto, 1fr, 1fr, 1fr),
      inset: 4.5pt,
      align: left,
      table.header([*Value*], [*Severity (S)*], [*Occurrence (O) over the service life*], [*Detection (D) in time to prevent the effect*]),
      [1], [No effect on security or availability], [Practically impossible under the assumptions], [Always detected by the device or the signer],
      [2], [Degraded operation, recoverable by a regular update], [Conceivable, but not expected], [Detected in most cases],
      [3], [Single devices lost, recoverable by on-site service], [Plausible once], [Detected in some cases],
      [4], [Fleet-wide loss of the update capability or of devices, recoverable by on-site service], [Likely], [Rarely detected],
      [5], [Persistent attacker code or permanent loss of devices], [Expected], [Not detectable before the effect occurs],
    )
  ],
  caption: [Rating scales of the failure mode analysis.],
) <tab-fmea-scales>

The ratings are expert judgements by the author. Occurrence is rated over the whole service life. A failure mode that requires a break first is therefore rated no more likely than the break itself. Detection rates whether a failure mode is noticed in time to prevent its effect. A function the baseline lacks is visible in its design, but the baseline offers no means to act on it. Noticing the gap does not prevent the effect, so it is rated D = 5.

=== Results
@tab-fmea lists the failure modes of the baseline. Sixteen are addressed by a property, three remain as residual risks and one requires no measure. Eighteen of the twenty have severity 5, which requires a measure on its own. Occurrence and detection therefore only decide for @fm-signer-error and @fm-root-fixed.

#let fn(body) = table.header(level: 2, repeat: false, table.cell(colspan: 8, fill: luma(235))[*#body*])

#[
#show figure: set block(breakable: true)
#figure(
  text(size: 7.5pt)[
    #set par(justify: false)
    #table(
      columns: (auto, 1.2fr, 1.2fr, 1.2fr, auto, auto, auto, auto),
      inset: 3.5pt,
      align: (left, left, left, left, center, center, center, left),
      table.header([*ID*], [*Failure mode*], [*Cause*], [*Effect*], [*S*], [*O*], [*D*], [*Measure*]),
      fn[Function 1: Verify an image before it is started],
      [#fm(<fm-disclosed-break>)], [Forged image accepted], [Disclosed break of the scheme or hash function of the only root], [Attacker code persists on all devices, no means to change the scheme], [5], [3], [5], [@prop-root-transition, @prop-revocation, @prop-replaceable-crypto],
      [#fm(<fm-undisclosed-break>)], [Forged image accepted], [Break exploited before its disclosure], [Attacker code persists until the device is migrated], [5], [2], [5], [Residual risk],
      [#fm(<fm-algorithm-confusion>)], [Image verified under a scheme other than that of its root], [Scheme taken from unauthenticated image metadata while several roots are trusted], [Attacker chooses the weakest trusted scheme or has a signature interpreted under another scheme, attacker code persists], [5], [3], [5], [@prop-root-overlap],
      [#fm(<fm-signer-error>)], [Image signed under a root the device does not trust], [Signer error], [Image rejected, the previous image keeps running], [2], [3], [1], [None],
      fn[Function 2: Adopt a new verification root],
      [#fm(<fm-root-fixed>)], [New root cannot be adopted without replacing verifier and all images in one step], [Root fixed at build time], [Images installed before the change no longer boot, a failed migration update leaves devices without a bootable image until on-site service], [4], [5], [5], [@prop-root-overlap],
      [#fm(<fm-unauthorised-root>)], [Root adopted without authorisation], [Debug interface, unsigned configuration field or other path not bound to a trusted root], [Attacker root trusted, all images signed under it accepted], [5], [3], [4], [@prop-root-transition],
      [#fm(<fm-root-takeover>)], [Attacker root adopted through the trusted root], [Break of the trusted root exploited before the transition to its successor is complete], [Attacker root trusted, the migration taken over by the attacker], [5], [2], [5], [Residual risk],
      [#fm(<fm-missed-migration>)], [New root never adopted], [Device offline or not updated during a migration], [Device keeps trusting a root that may be broken by then, attacker code persists], [5], [3], [4], [Residual risk],
      fn[Function 3: Revoke an old verification root],
      [#fm(<fm-revoked-root-replay>)], [Revoked root accepted again], [Replay of an image signed under the revoked root], [Downgrade to the broken scheme, attacker code persists], [5], [3], [5], [@prop-revocation],
      [#fm(<fm-boot-chain-rollback>)], [Earlier boot chain version runs again], [Replay of an earlier boot chain version signed under a trusted or a revoked root], [Flaws of the earlier verifier or trust in a revoked root return, attacker code persists], [5], [3], [5], [@prop-revocation],
      [#fm(<fm-revocation-undone>)], [Revocation undone], [Revocation state kept in storage the application can rewrite or reset], [Revoked root trusted again], [5], [2], [4], [@prop-revocation, @prop-boot-chain-integrity],
      [#fm(<fm-early-revocation>)], [Revocation committed before its successor is in place], [Wrong order of the migration steps, interruption between them, revocation delivered early by the attacker, revocation committed before the new boot chain has proven itself], [No bootable image or no working boot chain, devices lost fleet-wide], [5], [3], [3], [@prop-safe-transition],
      fn[Function 4: Replace the cryptographic code],
      [#fm(<fm-fixed-primitive>)], [Primitive cannot be replaced], [Primitive in fixed code, such as the first stage or the boot ROM], [Break of the primitive cannot be answered for the service life, hardware refresh], [5], [3], [5], [@prop-replaceable-crypto],
      [#fm(<fm-faulty-verifier>)], [New verifier code does not work], [Defect or wrong parameters in the new code], [Boot chain no longer starts, device permanently lost], [5], [3], [2], [@prop-safe-transition],
      [#fm(<fm-boot-chain-modified>)], [Boot chain modified by the application], [Boot chain kept writable so that it can be replaced, application compromised], [Boot chain code that skips verification runs on every reset, attacker code persists], [5], [3], [5], [@prop-boot-chain-integrity],
      fn[Function 5: Activate updated boot chain code],
      [#fm(<fm-inconsistent-activation>)], [Boot chain left inconsistent], [Power loss during the activation], [Boot chain no longer starts, device permanently lost], [5], [3], [4], [@prop-safe-transition],
      [#fm(<fm-toctou>)], [Code activated other than verified], [Code modified between verification and activation], [Unverified boot chain code runs on every reset, attacker code persists], [5], [2], [5], [@prop-safe-transition],
      [#fm(<fm-wrong-role>)], [Image activated in a role it was not signed for], [Applications and boot chain code signed under the same root, image type or target hardware not authenticated], [Application or boot chain of another device runs as boot chain code, device lost or attacker code persists], [5], [3], [4], [@prop-safe-transition],
      fn[Function 6: Provide the resources],
      [#fm(<fm-verifier-too-large>)], [Verifier of a future scheme does not fit], [Flash of the boot chain sized for the schemes known at commissioning], [Migration to the required scheme impossible, break cannot be answered, hardware refresh], [5], [3], [5], [@prop-bounded-cost],
      [#fm(<fm-revocation-exhausted>)], [Revocation storage exhausted], [Each revocation consumes fuses or counter values], [No further revocation possible, a later break cannot be answered], [5], [3], [5], [@prop-bounded-cost],
    )
  ],
  caption: [Failure modes of a conventional secure boot chain over the service life, with ratings and the resulting measures.],
) <tab-fmea>
]

@fm-undisclosed-break, @fm-root-takeover and @fm-missed-migration require a measure, but no property of the boot chain removes them. @fm-undisclosed-break and @fm-root-takeover stem from a break that is exploited before it is disclosed or before the device has left the broken root. Until then, a forged signature cannot be told apart from a genuine one. Requiring signatures under two independent schemes reduces both as long as only one of the schemes is broken, at a cost in flash and boot time. Whether this is worth it is decided in the architecture. @fm-missed-migration concerns a device that misses migrations. Its boot chain cannot adopt a root that is never delivered to it. All three are recorded as residual risks. @fm-signer-error requires no measure, since the device detects the error itself and keeps running the previous image.

=== Completeness <sec-fmea-completeness>
The failure modes are checked against the 18 threats of the IETF SUIT information model for firmware updates @rfc-9124. Unauthenticated images correspond to @fm-disclosed-break to @fm-algorithm-confusion, @fm-unauthorised-root, @fm-root-takeover and @fm-boot-chain-modified. Rollback corresponds to @fm-revoked-root-replay and @fm-boot-chain-rollback. A device that stays offline for a long time corresponds to @fm-missed-migration. Both threats of modification between verification and use correspond to @fm-toctou. Images of the wrong type, format, location or device correspond to @fm-wrong-role where they are activated as boot chain code. Extra code appended after a valid image is not a failure mode of the baseline. Its digest covers the header, the payload and the protected metadata of an image. The boot chain never starts anything beyond these parts. This only holds as long as a replaced verifier authenticates at least the same parts, which @prop-replaceable-crypto therefore requires. The remaining threats concern the transport and status reporting, the confidentiality of images, the signer, access rights, the installation of application images and rollback of applications under a trusted root. They lie outside the scope. Accidental causes and the needs of a migration over the service life have no counterpart among the SUIT threats. They only follow from the functions of the boot chain, so the SUIT threats serve as a check and not as the source of the failure modes.

== Properties
#property([Overlapping verification roots], <prop-root-overlap>) During a root transition, images signed under the old root and images signed under the new root must both be bootable until the transition is complete. The scheme under which an image is verified must follow from the trusted root and not from the image.

#property([Authenticated root transition], <prop-root-transition>) A new verification root may only be adopted if a root that is trusted at that moment authorises it. This lets a device "recognize future updates signed with the new certificates" @nsa-csa-immediate-actions.

#property([Irreversible revocation], <prop-revocation>) Revoking a verification root must be a one-way operation. Afterwards, neither the root nor any image signed under it is accepted again. Once a new version of the boot chain has proven itself, no previous version may run again. This corresponds to the instruction to remove references to old trust anchors @nsa-csa-immediate-actions.

#property([Safe transition], <prop-safe-transition>) Every change to the trusted roots or to the verifier code must be atomic with respect to power loss and must leave the device able to boot. The previous state has to remain available until the new one has proven itself. A root must not be revoked before an image signed under its successor is installed and the new boot chain has proven itself. Code must be activated exactly as it was verified and only in the role and on the device it was signed for. New code has proven itself once it has booted and confirmed that it works.

#property([Replaceable cryptography], <prop-replaceable-crypto>) Every cryptographic primitive the boot chain depends on must be replaceable in the field, including the hash function. This includes primitives in code that cannot itself be replaced, such as the boot ROM of the microcontroller or a fixed first stage. A replacement must satisfy @prop-root-transition to @prop-safe-transition and must authenticate at least the same parts of an image as the code it replaces. This addresses the call for "capacity for future algorithm updates" @nsa-pqc-press-release.

#property([Boot chain integrity], <prop-boot-chain-integrity>) The application must not be able to modify the code or the state of the boot chain, including its revocation state, although a replaceable boot chain has to stay writable for its own updates.

#property([Bounded cost], <prop-bounded-cost>) The flash, #gls("ram", first: false) and boot-time overhead of the agility mechanism must be bounded and known at commissioning, including the revocation storage each migration consumes. The flash of the boot chain must leave room for the verifier of a future scheme and the revocation storage must suffice for the migrations expected over the service life. #gls("ram", first: false) and boot time do not stem from a failure mode but from the project scope (@sec-project-scope).

#figure(
  text(size: 8.5pt)[
    #set par(justify: false)
    #table(
      columns: (auto, 1fr, 1fr, auto),
      inset: 4.5pt,
      align: left,
      table.header([*ID*], [*Property*], [*Primary motivation*], [*Failure modes*]),
      [@prop-root-overlap], [Old and new root overlap during a transition, scheme bound to the root], [Changing scheme without replacing the verifier and re-signing every image in a single step], [@fm-algorithm-confusion, @fm-root-fixed],
      [@prop-root-transition], [Root transition authorised by a trusted root], [Preventing an attacker from injecting a root of their own choosing], [@fm-disclosed-break, @fm-unauthorised-root],
      [@prop-revocation], [Irreversible revocation, including replayed images and earlier boot chain versions], [Removing old trust anchors, preventing downgrade to a broken root], [@fm-disclosed-break, @fm-revoked-root-replay to @fm-revocation-undone],
      [@prop-safe-transition], [Power-fail-safe transition, activation as verified and in the signed role, fallback for faulty verifier code], [No broken field devices due to updates], [@fm-early-revocation, @fm-faulty-verifier, @fm-inconsistent-activation to @fm-wrong-role],
      [@prop-replaceable-crypto], [Every cryptographic primitive replaceable, including the hash function and primitives in fixed code], [Capacity for future algorithms, no primitive bound to the device for its service life], [@fm-disclosed-break, @fm-fixed-primitive],
      [@prop-boot-chain-integrity], [Code and state of the boot chain not modifiable by the application], [No persistence of attacker code through a writable boot chain], [@fm-revocation-undone, @fm-boot-chain-modified],
      [@prop-bounded-cost], [Cost bounded and known at commissioning, reserve for future verifiers and migrations], [Fixed resources at commissioning], [@fm-verifier-too-large, @fm-revocation-exhausted],
    )
  ],
  caption: [Properties a crypto-agile boot architecture has to provide.],
) <tab-properties>
