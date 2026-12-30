"""Makes takes of the wolves and of footfalls with Stable Audio 3 Small SFX, a local model. Then cut_sounds.py picks and trims them.
Run it with the Python of a ComfyUI install that has the model:
    cd <empty folder for the takes>
    <ComfyUI>/.venv/bin/python gen_sounds.py <ComfyUI> <models folder>
It runs on the processor in full precision, about 3 s a take: on Apple's graphics chip (ComfyUI 0.44, PyTorch 2.12) the model's
audio decoder turns everything into crackle, whatever the settings."""
import os, sys, time, wave
COMFY, M = sys.argv[1], os.path.join(sys.argv[2], "")
SOUNDS = {          # what: (prompt, seconds, takes)
    "howl": ("A lone wolf howling, long mournful howl rising then falling, wildlife field recording", 7, 12),
    "howlfar": ("TrackType: SFX. A wolf howling far away in the mountains at dusk, long distant echoing howl", 7, 6),
    "pack": ("TrackType: SFX. A pack of wolves howling together, several overlapping long howls, wildlife field recording", 8, 8),
    "growl": ("TrackType: SFX. A wolf growling, low deep menacing throaty growl, close up, dry", 4, 12),
    "snarl": ("TrackType: SFX. An angry wolf snarling viciously with bared teeth, aggressive guttural snarl, close up, dry", 3, 12),
    "bite": ("TrackType: SFX. A wolf attacks with a short savage snarling bark and snap of its jaws, close up, dry", 2, 12),
    "yelp": ("TrackType: SFX. A wounded wolf yelps in pain, short high whimper, close up, dry", 2, 12),
    "alphagrowl": ("TrackType: SFX. A gigantic dire wolf growling, extremely deep rumbling guttural growl of a huge beast, close up", 5, 8),
    "alpharoar": ("TrackType: SFX. A gigantic wolf monster roaring and snarling with fury, deep powerful beast, close up", 4, 10),
    "alphahowl": ("TrackType: SFX. A gigantic wolf howling, very deep powerful low pitched howl, cavernous echo", 6, 8),
    "rat": ("TrackType: SFX. A small rat squeaks once, short high squeak, close up, dry", 2, 6),
    "stepdirt": ("TrackType: SFX. Footsteps of leather boots on soft packed dirt, muffled dull thuds, slow separate steps, close up, dry foley", 8, 5),
    "stepgrass": ("TrackType: SFX. Footsteps of leather boots in soft grass, muffled quiet rustling, slow separate steps, close up, dry foley", 8, 5),
    "stepstone": ("TrackType: SFX. Footsteps of leather boots on hard stone floor, crisp clear taps, slow separate steps, close up, dry foley", 8, 5),
    "stepwood": ("TrackType: SFX. Footsteps of leather boots on wooden floorboards, crisp hollow knocks, slow separate steps, close up, dry foley", 8, 5),
}
sys.path.insert(0, COMFY)
sys.argv = ["x", "--cpu", "--force-fp32", "--fp32-vae", "--fp32-text-enc"]
import comfy.options; comfy.options.enable_args_parsing()
import torch,comfy.sd,comfy.sample,comfy.model_management as mm,numpy as np
torch.set_grad_enabled(False)
model,_,vae,_=comfy.sd.load_checkpoint_guess_config(M+"checkpoints/stable_audio_3_small_sfx.safetensors",output_vae=True,output_clip=False)
clip=comfy.sd.load_clip([M+"text_encoders/t5gemma_b_b_ul2.safetensors"],clip_type=comfy.sd.CLIPType.STABLE_AUDIO)
import comfy.ldm.audio.vae_sa3
def save(name,a,sr=44100):
    a=a/max(1e-6,a.abs().max())*0.95
    w=wave.open(name+".wav","wb"); w.setnchannels(a.shape[0]); w.setsampwidth(2); w.setframerate(sr)
    w.writeframes((a.T.clamp(-1,1).numpy()*32767).astype("<i2").tobytes()); w.close()
neg=clip.encode_from_tokens_scheduled(clip.tokenize(""))
for name, text, sec, seed in [("%s_%d" % (k, i), t, s, 2000 + i * 61) for k, (t, s, n) in SOUNDS.items() for i in range(n)]:
    t=time.time()
    pos=clip.encode_from_tokens_scheduled(clip.tokenize(text))
    lat=torch.zeros([1,64,round(sec*44100/2048/2)*2])
    lat=comfy.sample.fix_empty_latent_channels(model,lat,None,2048)
    noise=comfy.sample.prepare_noise(lat,seed)
    s=comfy.sample.sample(model,noise,8,1.0,"lcm","simple",pos,neg,lat,seed=seed,disable_pbar=True)
    save(name,vae.decode(s).movedim(-1,1)[0].float().cpu())
    print(name,round(time.time()-t,1),flush=True)
