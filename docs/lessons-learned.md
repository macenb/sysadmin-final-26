# Lessons Learned

What went well, what failed or took longer than planned, what you would do differently, and one recommendation for next year’s students.

### What went well

I liked doing AI generation of terraform and ansible for stuff. It was cool to get to look at and debug terraform in building out the infrastructure. Deploying another CA was also nice.

### What took longer than planned

Like most things... I had to debug and iterate on my ansible all the time as my design had to evolve from my simple proposal to the actual final project. It was nice using AI to do a lot of the iteration work, but I manually tested and debugged rather than handing over all control to AI. I also had to guide it specifically away from some actions.

Doing the signing took forever because I had to fix an ansible bug where it wasn't overwriting the cosign keys after I regenerated them with the right password, so I had to find that and then fix it. I also didn't ever get Wazuh working the way I wanted to. I was able to get all devices connected, but trying to forward any genuine logs from container processes never really worked. I was able to get logs from docker on container start and stuff and some success logs for like when mounts actually happened, but most of the things that were genuinely blocked by the containers didn't show up in logs at all. I had to lowkey shortcut some stuff to get the log I used in my demo, but I just wanted to show forwarding.

### What I would do differently

Probably start earlier lol. Ik that's entirely on me, but maybe I would choose a different lab instead of this one. It really didn't seem well-thought-out and didn't teach much that would be actually used aside from the CA stuff. All of the container security stuff was pretty weird and trying to forward logs from containers is so weird. The project mostly didn't seem scoped very well since it took in so many different things when it could have been narrowed to actually teach something specific about container security. I'd never use a similar infrastructure ever if I had any choice in the matter, specifically using windows server as I did.

### One recommendation for next year's students

Don't do the container project. It's just a lot of unrelated pieces not really covered in class to bring together a patchy framework with a lot of bugs along the way. Looking back, I probably would have done the SOC-in-a-box on my home infrastructure and that would have been cool. 