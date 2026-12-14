// Engine_Pandemonoizium
// pandemoNOIZium v1.1.0 - SPIKE the Percussionist
//
// bites:  one-shot slices of the sample buffer (a skull being caught,
//         struck, dropped or bouncing). rate glide, pan, bit depth.
//         a pool of voices: when it's full the oldest bite lets go.
// burns:  a skull in the pit. its bite loops while the bit depth keeps
//         dropping until it crumbles to crackle and silence. speed can be
//         changed while it burns (INFERNO / burn the whole pit).
// strings: (HELL HARP) a skull hits a harp string. the bite, pitched to the
//         string's note, and/or a plucked string (karplus) that the bite itself
//         sets ringing. blend 0 = all bite, 1 = all string.
// loops: (HELL PACHINKO) a bite looping, held, then fading to nothing: the maw
//         chewing a skull, or a skull sinking into the lava (sink = it goes dark and
//         muffled as it fades).
// factory: (FACTORY) a bite with a tone (scrubbed brighter / tarred darker), and the
//         four monsters' gobbles: echo (tempo echoes with feedback), furnace (the bite
//         looping as it burns up inside: rising distortion), grind (a granular smear).
// master: place level (fades when you leave a place), reverb, the
//         underworld rumble (map), limiter.
//         v1.1 (BONEYARD): the graveyard quake's stutter. everything in the place keeps
//         repeating its last slice (stut = slice length in s, 0 = off); every
//         \stutter command grabs a fresh slice, so new sounds come through on the next grab.
//
// with no sample loaded the engine builds its own hell kit (16 hits).
// after every load it sends /pdm/loaded to lua (port 10111):
//   duration, 64 overview peaks, onset count, onset times...

Engine_Pandemonoizium : CroneEngine {
	var buf, placeBus, biteGroup, burnGroup, master, stutBuf;
	var voices, maxVoices = 24, burnSpeed = 1;
	var lua;

	*new { arg context, doneCallback;
		^super.new(context, doneCallback);
	}

	// tell lua what's in the buffer: length, a picture of it, where the hits are
	report { arg arr, sr, onsetsGiven;
		var dur = arr.size / sr;
		var peaks = Array.fill(64, { 0 });
		var chunk = (arr.size / 64).max(1);
		var onsets, msg;
		// overview: every 4th sample is plenty for a 64-bar picture
		forBy(0, arr.size - 1, 4, { |i|
			var k = (i / chunk).floor.asInteger.min(63);
			var a = arr[i].abs;
			if(a > peaks[k], { peaks[k] = a });
		});
		onsets = onsetsGiven ?? { this.findOnsets(arr, sr) };
		msg = ["/pdm/loaded", dur] ++ peaks ++ [onsets.size] ++ onsets;
		lua.sendMsg(*msg);
	}

	// energy jumps, strongest 64 kept, in time order
	findOnsets { arg arr, sr;
		var hop = 512, n = (arr.size / hop).floor.asInteger;
		var e = Array.fill(n, 0), found = List.new, last = -1000;
		var gap = (0.06 * sr / hop).ceil.asInteger;
		n.do({ |f|
			var s = 0, base = f * hop;
			forBy(base, (base + hop - 1).min(arr.size - 1), 4, { |i| s = s + (arr[i] * arr[i]) });
			e[f] = s / (hop / 4);
		});
		n.do({ |f|
			var prev = 0, cnt = 0;
			(1..4).do({ |b| if(f - b >= 0, { prev = prev + e[f - b]; cnt = cnt + 1 }) });
			prev = if(cnt > 0, { prev / cnt }, { 0 });
			if((e[f] > 0.0004) and: { e[f] > (prev * 2.2 + 0.00001) } and: { (f - last) >= gap }, {
				found.add([f * hop / sr, e[f] / (prev + 0.00001)]);
				last = f;
			});
		});
		if(found.size == 0, { ^[0] });
		found = found.asArray.sort({ |a, b| a[1] > b[1] }).keep(64);
		^found.collect({ |p| p[0] }).sort;
	}

	// the hell kit: 16 hits, a quarter second each
	genKit {
		var s = context.server;
		var sr = s.sampleRate ? 48000;
		var len = (0.25 * sr).asInteger, n = 16;
		var arr = FloatArray.newClear(n * len);
		n.do({ |k|
			var type = k % 8, sc = if(k >= 8, { [1.5, 0.7, 1.33, 0.8, 1.6, 0.75, 1.25, 0.6][type] }, { 1 });
			var ph = 0, prevN = 0;
			len.do({ |i|
				var t = i / sr, v = 0, nz = 1.0.rand2, f;
				switch(type,
					0, { f = (50 + (120 * exp(t * -30))) * sc; ph = ph + (f / sr); v = sin(2pi * ph) * exp(t * -7) },
					1, { v = (sin(2pi * 180 * sc * t) * exp(t * -20) * 0.4) + (nz * exp(t * -14) * 0.6) },
					2, { v = [317, 731, 1129, 1693].sum({ |fr| sin(2pi * fr * sc * t) }) * exp(t * -9) * 0.25 },
					3, { v = (nz - prevN) * 0.5 * exp(t * -40 / sc) },
					4, { f = (90 + (60 * exp(t * -15))) * sc; ph = ph + (f / sr); v = sin(2pi * ph) * exp(t * -6) },
					5, { v = (sin(2pi * 523 * sc * t) + (0.5 * sin(2pi * 1307 * sc * t))) * exp(t * -5) * 0.4 },
					6, { v = ((2 * ((t * 55 * sc).frac)) - 1) * (0.6 + (0.4 * sin(2pi * 9 * t))) * exp(t * -4) * 0.4 },
					7, { v = nz * exp(t * -3) * 0.4 * ((sin(2pi * 7 * sc * t) * 0.5) + 0.5) }
				);
				prevN = nz;
				if((len - i) < 240, { v = v * ((len - i) / 240) });
				if(i < 24, { v = v * (i / 24) });
				arr[(k * len) + i] = v.clip(-1, 1) * 0.9;
			});
		});
		Buffer.loadCollection(s, arr, 1, { |b|
			var old = buf;
			buf = b;
			if(old.notNil, { { old.free }.defer(3) });
			this.report(arr, sr, Array.fill(n, { |k| k * 0.25 }));
		});
	}

	alloc {
		var s = context.server;
		lua = NetAddr("127.0.0.1", 10111);
		voices = List.new;
		placeBus = Bus.audio(s, 2);
		biteGroup = Group.new(context.xg, \addToHead);
		burnGroup = Group.after(biteGroup);

		SynthDef(\pdmBite, {
			arg out = 0, buf = 0, start = 0, dur = 0.2, rate = 1, rateEnd = 1, glide = 0.01,
			pan = 0, amp = 0.8, bits = 16, gate = 1;
			var sr = BufSampleRate.ir(buf);
			var r = Line.kr(rate, rateEnd, glide.max(0.001));
			var sig = PlayBuf.ar(1, buf, BufRateScale.ir(buf) * r, 1, start * sr, 0);
			var env = EnvGen.ar(Env([0, 1, 1, 0], [0.003, (dur - 0.006).max(0.001), 0.003]), doneAction: 2);
			var kill = EnvGen.ar(Env.asr(0, 1, 0.01), gate, doneAction: 2);
			var steps = 2 ** (bits.clip(1, 16) - 1);
			sig = (sig * steps).round(1) / steps;
			Out.ar(out, Pan2.ar(sig * env * kill * amp, pan.clip(-1, 1)));
		}).add;

		SynthDef(\pdmBurn, {
			arg out = 0, buf = 0, start = 0, len = 0.2, rate = 1, time = 4, speed = 1, pan = 0, amp = 0.5;
			var sr = BufSampleRate.ir(buf);
			var prog = Sweep.kr(0, speed / time.max(0.05)).clip(0, 1);
			var trig = Impulse.kr(1 / len.max(0.02));
			var sig = PlayBuf.ar(1, buf, BufRateScale.ir(buf) * rate, trig, start * sr, 0);
			var bits = (12 - (prog * 11.5)).max(0.5);
			var steps = 2 ** (bits - 1);
			var crushed = (sig * steps).round(1) / steps;
			var gritty = Latch.ar(crushed, Impulse.ar(prog.linexp(0, 1, 16000, 600)));
			var crackle = Decay2.ar(Dust.ar(prog.linlin(0, 1, 3, 40)), 0.0005, 0.004) * WhiteNoise.ar * prog;
			var env = prog.linlin(0.85, 1, 1, 0) * EnvGen.kr(Env([0, 1], [0.02]));
			FreeSelf.kr(prog >= 1);
			Out.ar(out, Pan2.ar(((gritty * 0.8) + (crackle * 0.3)) * env * amp, pan.clip(-1, 1)));
		}).add;

		SynthDef(\pdmLoop, {
			arg out = 0, buf = 0, start = 0, len = 0.2, rate = 1, hold = 1, fade = 2,
			pan = 0, amp = 0.8, bits = 16, sink = 0, chew = 0;
			var sr = BufSampleRate.ir(buf);
			var trig = Impulse.kr(1 / len.max(0.02));
			var pos = Select.kr(rate < 0, [start, start + (len * rate.abs)]) * sr;
			// chew: the maw grinding it down: lower and wobbling...
			var r = rate * (1 - (chew.clip(0, 1) * 0.5)) * (1 + (LFNoise1.kr(7) * chew * 0.08));
			var sig = PlayBuf.ar(1, buf, BufRateScale.ir(buf) * r, trig, pos, 0);
			// ...the jaws chomping, with a crunch on every bite
			// v0.3.1: the jaws start OPEN (low), so there's no crunch / clack the instant
			// the maw snaps shut; the first chomp comes a beat later
			var jaw = LFPulse.kr(4.5 + (chew * 1.5), 0.6, 0.55).lag(0.008);
			var chomp = Decay2.ar(Trig.ar(K2A.ar(jaw), 0.001), 0.001, 0.03) * HPF.ar(WhiteNoise.ar, 1500);
			var env = EnvGen.kr(Env([0, 1, 1, 0], [0.02 + (chew * 0.05), hold.max(0), fade.max(0.05)], [0, 0, -3]), doneAction: 2);
			var gone = Line.kr(0, 1, (hold + fade).max(0.05));
			var cut = 14000 * ((180 / 14000) ** (gone * sink.clip(0, 1)));
			var steps = 2 ** ((bits.min(16 - (chew * 12))).clip(1, 16) - 1);
			sig = (sig * steps).round(1) / steps;
			sig = Select.ar(chew > 0.01, [sig, Latch.ar(sig, Impulse.ar(chew.clip(0.01, 1).linexp(0.01, 1, 20000, 2500)))]);
			sig = SelectX.ar(chew.clip(0, 1), [sig, (sig * (1 + (chew * 9))).tanh * 0.45]);
			sig = (sig * (1 - (chew * 0.85 * (1 - jaw)))) + (chomp * chew * 0.35);
			sig = LPF.ar(sig, cut.clip(60, 18000));
			Out.ar(out, Pan2.ar(sig * env * amp, pan.clip(-1, 1)));
		}).add;

		SynthDef(\pdmString, {
			arg out = 0, buf = 0, start = 0, dur = 0.2, rate = 1, freq = 220, blend = 0.5,
			ring = 2, pan = 0, amp = 0.8, gate = 1;
			var sr = BufSampleRate.ir(buf);
			var bite = PlayBuf.ar(1, buf, BufRateScale.ir(buf) * rate, 1, start * sr, 0);
			var benv = EnvGen.ar(Env([0, 1, 1, 0], [0.003, (dur - 0.006).max(0.001), 0.003]));
			// the first few ms of the bite (plus a tiny click) are what plucks the string
			var exc = (bite * EnvGen.ar(Env.perc(0.0005, 0.025))) + (WhiteNoise.ar(0.15) * EnvGen.ar(Env.perc(0, 0.004)));
			var str = Pluck.ar(exc, Impulse.ar(0), 0.05, freq.clip(30, 4000).reciprocal, ring.max(0.05), 0.35);
			var life = Line.kr(0, 0, dur.max(ring * 1.3) + 0.1, doneAction: 2);
			var kill = EnvGen.ar(Env.asr(0, 1, 0.02), gate, doneAction: 2);
			var sig = (bite * benv * (1 - blend)) + (LeakDC.ar(str) * blend * 1.6);
			Out.ar(out, Pan2.ar(sig * kill * amp, pan.clip(-1, 1)));
		}).add;


		// FACTORY: a skull being worked on a belt. tone -1 (tarred: dark) ... +1 (scrubbed: bright)
		// rasp 0-1 (v0.4.5): sawn skulls: a buzzing sawtooth chop through the bite, rougher each cut
		SynthDef(\pdmFac, {
			arg out = 0, buf = 0, start = 0, dur = 0.2, rate = 1, pan = 0, amp = 0.8, bits = 16, tone = 0, rasp = 0, gate = 1;
			var sr = BufSampleRate.ir(buf);
			var sig = PlayBuf.ar(1, buf, BufRateScale.ir(buf) * rate, 1, start * sr, 0);
			var env = EnvGen.ar(Env([0, 1, 1, 0], [0.003, (dur - 0.006).max(0.001), 0.003]), doneAction: 2);
			var kill = EnvGen.ar(Env.asr(0, 1, 0.01), gate, doneAction: 2);
			var steps = 2 ** (bits.clip(1, 16) - 1);
			var cut = 18000 * ((220 / 18000) ** (tone.neg.clip(0, 1)));
			var r = rasp.clip(0, 1);
			var teeth = LFSaw.ar(45 + (r * 75)).range(0, 1);
			sig = (sig * steps).round(1) / steps;
			sig = sig * (1 - (r * (1 - teeth)));
			sig = SelectX.ar(r, [sig, (sig * (1 + (r * 5))).tanh * 0.7]);
			sig = LPF.ar(sig, cut.clip(100, 18000));
			sig = BHiShelf.ar(sig, 2800, 1, tone.clip(0, 1) * 9);
			Out.ar(out, Pan2.ar(sig * env * kill * amp, pan.clip(-1, 1)));
		}).add;

		// the echo creature: the bite, then echoes in time, each a little darker
		SynthDef(\pdmEcho, {
			arg out = 0, buf = 0, start = 0, dur = 0.2, rate = 1, pan = 0, amp = 0.8, bits = 16, tone = 0,
			delay = 0.375, fb = 0.5;
			var sr = BufSampleRate.ir(buf);
			var sig = PlayBuf.ar(1, buf, BufRateScale.ir(buf) * rate, 1, start * sr, 0);
			var env = EnvGen.ar(Env([0, 1, 1, 0], [0.003, (dur - 0.006).max(0.001), 0.003]));
			var steps = 2 ** (bits.clip(1, 16) - 1);
			var cut = 18000 * ((220 / 18000) ** (tone.neg.clip(0, 1)));
			var dt = delay.clip(0.02, 1.9), f = fb.clip(0, 0.92);
			var tail = (dur + (dt * (log(0.001) / log(f.max(0.05))))).clip(0.3, 14);
			var fbk, wet, life;
			sig = (sig * steps).round(1) / steps;
			sig = LPF.ar(sig, cut.clip(100, 18000)) * env;
			fbk = LocalIn.ar(1);
			wet = DelayC.ar(sig + (fbk * f), 2, (dt - ControlDur.ir).max(0.001));
			LocalOut.ar(LPF.ar(HPF.ar(wet, 120), 4500));
			life = EnvGen.kr(Env([1, 1, 0], [tail, 0.2]), doneAction: 2);
			Out.ar(out, Pan2.ar(sig, pan.clip(-1, 1)) * amp
				+ (Pan2.ar(wet, (pan + (LFTri.kr(1 / (dt * 2)) * 0.5)).clip(-1, 1)) * amp * 0.8 * life));
		}).add;

		// the furnace belly: the bite loops while it burns up inside, the distortion
		// climbing, the top end going, a roar and crackle under it
		SynthDef(\pdmFurnace, {
			arg out = 0, buf = 0, start = 0, len = 0.2, rate = 1, time = 1.2, pan = 0, amp = 0.8, drive = 0.7;
			var sr = BufSampleRate.ir(buf);
			var prog = Line.kr(0, 1, time.max(0.1), doneAction: 2);
			var trig = Impulse.kr(1 / len.max(0.02));
			var sig = PlayBuf.ar(1, buf, BufRateScale.ir(buf) * rate, trig, start * sr, 0);
			var g = 1 + (drive.clip(0, 1) * (6 + (prog * 34)));
			var steps = 2 ** ((12 - (prog * 8 * drive.clip(0, 1))).max(2) - 1);
			var roar = LPF.ar(BrownNoise.ar, 160 + (prog * 300)) * prog * drive;
			var crackle = Decay2.ar(Dust.ar(8 + (prog * 30)), 0.0005, 0.004) * WhiteNoise.ar * 0.5;
			var env = EnvGen.kr(Env([0, 1, 1, 0], [0.01, time * 0.55, time * 0.45], [0, 0, -2]));
			sig = (sig * steps).round(1) / steps;
			sig = (sig * g).tanh * 0.5;
			sig = LPF.ar(sig + roar, 9000 * ((500 / 9000) ** prog));
			Out.ar(out, Pan2.ar((sig + (crackle * drive)) * env * amp, pan.clip(-1, 1)));
		}).add;

		// the grinder: the bite ground into a granular smear, crawling through itself
		SynthDef(\pdmGrind, {
			arg out = 0, buf = 0, start = 0, len = 0.2, rate = 1, time = 1.5, pan = 0, amp = 0.8, smear = 0.6;
			var bd = BufDur.ir(buf);
			var sm = smear.clip(0, 1);
			var prog = Line.kr(0, 1, time.max(0.1), doneAction: 2);
			var dens = 18 + (sm * 50);
			var trig = Impulse.ar(dens);
			var pos = (start + (len * ((prog * 0.8) + (WhiteNoise.kr * 0.25 * sm)).clip(0, 1))) / bd.max(0.001);
			var gd = 0.025 + (sm * 0.07);
			var gr = GrainBuf.ar(2, trig, gd, buf, rate * (1 + (WhiteNoise.kr * 0.03 * sm)), pos.clip(0, 1), 2,
				(pan + (WhiteNoise.kr * 0.6 * sm)).clip(-1, 1));
			var env = EnvGen.kr(Env([0, 1, 1, 0], [0.03, time * 0.5, time * 0.47], [0, 0, -3]));
			var steps = 2 ** (9 - 1);
			gr = (gr * steps).round(1) / steps;
			Out.ar(out, gr * env * amp * 0.9);
		}).add;

		// 2 s of the place's sound, always being written, for the quake stutter
		stutBuf = Buffer.alloc(s, 96000, 2);

		SynthDef(\pdmMaster, {
			arg in = 0, out = 0, place = 1, fade = 2, verb = 0.2, room = 0.6, rumble = 0, amp = 0.8,
			sbuf = 0, stut = 0, t_grab = 0, t_sweep = 0, swdur = 1, swlo = 400;
			var sig = In.ar(in, 2) * Lag.kr(place, fade);
			// v1.4 DATA PIT scope: a resonant low-pass sweeps down and back up over swdur s (out of the way otherwise)
			var sw = EnvGen.kr(Env([0, 1, 0], [0.4, 0.6], \sin), t_sweep, timeScale: swdur.max(0.05));
			var cutf = 18000 * ((swlo.clip(60, 18000) / 18000) ** sw);
			var swet = (sw * 6).clip(0, 1);
			var frames = BufFrames.kr(sbuf);
			var w = Phasor.ar(0, 1, 0, frames);
			var len = (stut.max(0.01) * SampleRate.ir).min(frames * 0.45);
			var grab = K2A.ar(t_grab);
			var endp = Latch.ar(w, grab);
			var r = Phasor.ar(grab, 1, 0, len);
			var rd = BufRd.ar(2, sbuf, (endp - len + r).wrap(0, frames), 1, 2);
			var edge = (r.min(len - r) / (0.004 * SampleRate.ir)).clip(0, 1);
			var on = Lag.kr(stut > 0, 0.01);
			var rum = (LPF.ar(BrownNoise.ar, 90) * 0.6) + (SinOsc.ar(36 + LFNoise1.kr(0.07, 3)) * 0.25);
			rum = rum * LFNoise2.kr(0.2).range(0.4, 1) * Lag.kr(rumble, 1.5);
			BufWr.ar(sig, sbuf, w);
			sig = (sig * (1 - on)) + (rd * edge * on);
			sig = (sig * (1 - swet)) + (RLPF.ar(sig, cutf.clip(60, 18000), 0.3) * swet);
			sig = FreeVerb2.ar(sig[0], sig[1], verb.clip(0, 1), room.clip(0, 1), 0.5);
			sig = sig + Pan2.ar(rum, LFNoise1.kr(0.05) * 0.4);
			sig = Limiter.ar(LeakDC.ar(sig) * amp, 0.95);
			Out.ar(out, sig);
		}).add;

		s.sync;

		master = Synth.new(\pdmMaster, [\in, placeBus.index, \out, context.out_b.index, \sbuf, stutBuf.bufnum],
			context.xg, \addToTail);

		// a skull's bite: start (s), dur (s), rate, rate at the end, glide (s), pan, amp, bits
		this.addCommand(\bite, "ffffffff", { |msg|
			var x;
			if(buf.notNil, {
				while({ voices.size >= maxVoices }, { voices.removeAt(0).set(\gate, 0) });
				x = Synth(\pdmBite, [\out, placeBus.index, \buf, buf.bufnum,
					\start, msg[1], \dur, msg[2], \rate, msg[3], \rateEnd, msg[4],
					\glide, msg[5], \pan, msg[6], \amp, msg[7], \bits, msg[8]], biteGroup);
				voices.add(x);
				x.onFree({ voices.remove(x) });
			});
		});

		// a harp string: start (s), dur (s), rate, freq, blend, ring (s), pan, amp
		this.addCommand(\string, "ffffffff", { |msg|
			var x;
			if(buf.notNil, {
				while({ voices.size >= maxVoices }, { voices.removeAt(0).set(\gate, 0) });
				x = Synth(\pdmString, [\out, placeBus.index, \buf, buf.bufnum,
					\start, msg[1], \dur, msg[2], \rate, msg[3], \freq, msg[4],
					\blend, msg[5], \ring, msg[6], \pan, msg[7], \amp, msg[8]], biteGroup);
				voices.add(x);
				x.onFree({ voices.remove(x) });
			});
		});

		// a looping bite that holds, then fades: start (s), loop len (s), rate (- = backwards),
		// hold (s), fade (s), pan, amp, bits, sink (0-1), chew (0-1)
		this.addCommand(\loop, "ffffffffff", { |msg|
			if(buf.notNil, {
				Synth(\pdmLoop, [\out, placeBus.index, \buf, buf.bufnum,
					\start, msg[1], \len, msg[2], \rate, msg[3], \hold, msg[4], \fade, msg[5],
					\pan, msg[6], \amp, msg[7], \bits, msg[8], \sink, msg[9], \chew, msg[10]], burnGroup);
			});
		});


		// FACTORY: a worked skull: start (s), dur (s), rate, pan, amp, bits, tone, rasp
		this.addCommand(\fac, "ffffffff", { |msg|
			var x;
			if(buf.notNil, {
				while({ voices.size >= maxVoices }, { voices.removeAt(0).set(\gate, 0) });
				x = Synth(\pdmFac, [\out, placeBus.index, \buf, buf.bufnum,
					\start, msg[1], \dur, msg[2], \rate, msg[3], \pan, msg[4], \amp, msg[5],
					\bits, msg[6], \tone, msg[7], \rasp, msg[8]], biteGroup);
				voices.add(x);
				x.onFree({ voices.remove(x) });
			});
		});

		// the echo creature: start, dur, rate, pan, amp, bits, tone, delay (s), feedback
		this.addCommand(\echo, "fffffffff", { |msg|
			if(buf.notNil, {
				Synth(\pdmEcho, [\out, placeBus.index, \buf, buf.bufnum,
					\start, msg[1], \dur, msg[2], \rate, msg[3], \pan, msg[4], \amp, msg[5],
					\bits, msg[6], \tone, msg[7], \delay, msg[8], \fb, msg[9]], burnGroup);
			});
		});

		// the furnace belly: start, loop len (s), rate, time (s), pan, amp, drive
		this.addCommand(\furnace, "fffffff", { |msg|
			if(buf.notNil, {
				Synth(\pdmFurnace, [\out, placeBus.index, \buf, buf.bufnum,
					\start, msg[1], \len, msg[2], \rate, msg[3], \time, msg[4], \pan, msg[5],
					\amp, msg[6], \drive, msg[7]], burnGroup);
			});
		});

		// the grinder: start, len (s), rate, time (s), pan, amp, smear
		this.addCommand(\grind, "fffffff", { |msg|
			if(buf.notNil, {
				Synth(\pdmGrind, [\out, placeBus.index, \buf, buf.bufnum,
					\start, msg[1], \len, msg[2], \rate, msg[3], \time, msg[4], \pan, msg[5],
					\amp, msg[6], \smear, msg[7]], burnGroup);
			});
		});

		// a skull burning in the pit: start (s), loop length (s), rate, burn time (s), pan, amp
		this.addCommand(\burn, "ffffff", { |msg|
			if(buf.notNil, {
				Synth(\pdmBurn, [\out, placeBus.index, \buf, buf.bufnum,
					\start, msg[1], \len, msg[2], \rate, msg[3], \time, msg[4],
					\speed, burnSpeed, \pan, msg[5], \amp, msg[6]], burnGroup);
			});
		});

		// every burning skull burns this many times faster (1 = normal)
		this.addCommand(\burnSpeed, "f", { |msg|
			burnSpeed = msg[1];
			burnGroup.set(\speed, burnSpeed);
		});

		// place level and how long it takes to get there
		this.addCommand(\place, "ff", { |msg| master.set(\fade, msg[2], \place, msg[1]) });

		// silence everything at once (after a place has faded away)
		this.addCommand(\killAll, "", { |msg|
			biteGroup.set(\gate, 0);
			burnGroup.freeAll;
			voices.clear;
		});

		// BONEYARD quake: repeat the last len seconds of everything (0 = stop). each call grabs a fresh slice.
		this.addCommand(\stutter, "f", { |msg| master.set(\stut, msg[1], \t_grab, 1) });

		// v1.4 DATA PIT: a filter sweep over everything: dur (s), the lowest cutoff (Hz)
		this.addCommand(\sweep, "ff", { |msg| master.set(\swdur, msg[1], \swlo, msg[2], \t_sweep, 1) });

		this.addCommand(\maxVoices, "i", { |msg| maxVoices = msg[1].asInteger.clip(4, 64) });

		[\rumble, \verb, \room, \amp].do({ |key|
			this.addCommand(key, "f", { |msg| master.set(key, msg[1]) });
		});

		this.addCommand(\loadSample, "s", { |msg|
			var path = msg[1].asString;
			Buffer.readChannel(s, path, channels: [0], action: { |b|
				var old = buf;
				buf = b;
				if(old.notNil, { { old.free }.defer(3) });
				b.loadToFloatArray(action: { |arr| this.report(arr, b.sampleRate, nil) });
			});
		});

		this.addCommand(\genKit, "", { |msg| this.genKit });

		// fallback for lua: the buffer's length
		this.addPoll(\dur, { if(buf.notNil, { buf.duration }, { 0 }) });
	}

	free {
		master.free;
		biteGroup.free;
		burnGroup.free;
		if(buf.notNil, { buf.free });
		placeBus.free;
		stutBuf.free;
	}
}
