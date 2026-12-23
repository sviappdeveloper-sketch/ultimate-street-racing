"""Generates the 21 extra track layouts (scripts/core/track_layouts.gd). Boğaz is hand made in track_defs.gd.
Each layout: seeded random hull -> displaced -> relaxed until corner radius, clearance and slope are fine."""
import numpy as np, sys
from scipy.interpolate import splprep, splev
# id, title, place, theme, seed, length, twist(0..1), hills m, base y, half width, zones, weather, tod, laps, ramps, tag
T=[
("halic","Haliç Turu","İstanbul","istanbul_gunduz",3,3000,.45,10,4,8.5,"city coast city hill","acik","gunduz",2,2),
("peribacalari","Peri Bacaları","Kapadokya","kapadokya",11,3500,.55,34,20,8.5,"canyon village canyon open","acik","gunduz",2,3),
("toros","Toros Virajları","Akdeniz","toros",5,3700,.85,70,30,8,"mountain tunnel mountain forest","acik","aksam",2,1),
("yayla","Yayla Yolu","Karadeniz","karadeniz",8,3300,.75,55,30,8,"forest village meadow forest","yagmur","gunduz",2,1),
("ege","Ege Kıyısı","İzmir","ege",21,3400,.5,16,5,8.5,"coast ruins village coast","acik","gunduz",2,2),
("coloto","Çöl Otoyolu","Dubai","dubai_col",14,4300,.2,6,6,10.5,"desert downtown desert open","acik","aksam",2,3),
("marina","Marina Gecesi","Dubai","dubai_marina",33,3200,.45,6,5,9.5,"downtown harbor downtown bridge","acik","gece",2,2),
("neon","Neon Tokyo","Tokyo","tokyo",27,3100,.6,12,8,8.5,"neon downtown tunnel neon","yagmur","gece",2,2),
("gecit","Sonbahar Geçidi","Japonya","japon_dag",40,3300,.95,60,30,7.5,"mountain forest mountain village","acik","aksam",2,0),
("alp","Alp Zirvesi","Alpler","alp",17,3600,.7,70,40,8,"snow village tunnel snow","acik","gunduz",2,2),
("kutup","Kuzey Işıkları","Kutup","kutup",52,3800,.4,18,8,9,"snow open snow harbor","acik","gece",2,2),
("kanyon","Kızıl Kanyon","Batı çölü","kanyon",23,4000,.55,40,30,9,"canyon desert bridge canyon","acik","gunduz",2,4),
("sahra","Sahra Fırtınası","Sahra","sahra",31,4200,.35,24,12,9.5,"desert ruins desert village","firtina","gunduz",2,4),
("tropik","Tropik Ada","Okyanus","tropik",19,3300,.55,22,5,8.5,"coast jungle village coast","acik","gunduz",2,3),
("volkan","Volkan Adası","Okyanus","volkan",44,3500,.65,45,14,8.5,"lava coast lava tunnel","acik","aksam",2,3),
("konteyner","Konteyner Limanı","Mersin","liman",61,2800,.75,4,4,8.5,"harbor industrial harbor industrial","yagmur","gece",3,2),
("pist34","Pist 34","Havaalanı","havaalani",12,3600,.25,2,5,12,"airport industrial airport open","acik","gece",2,3),
("anadolu","Anadolu Ringi","Yarış pisti","ring",36,3600,.75,18,8,9,"circuit circuit forest circuit","acik","gunduz",3,0),
("kiyi_ringi","Kıyı Ringi","Yarış pisti","ring_gece",48,3300,.7,6,5,9,"circuit coast circuit downtown","acik","gece",3,0),
("metropol","Gökdelenler","Amerika","metropol",29,3400,.4,14,10,9.5,"downtown bridge downtown tunnel","acik","gunduz",2,2),
("ova","Ayçiçeği Ovası","Trakya","ova",15,3700,.45,18,10,8.5,"farm village farm forest","acik","gunduz",2,2),
]
def resample(P,n):
    d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(np.r_[P,P[:1]],axis=0),axis=1))]
    t=np.linspace(0,d[-1],n,endpoint=False);Q=np.r_[P,P[:1]]
    return np.c_[np.interp(t,d,Q[:,0]),np.interp(t,d,Q[:,1])],d[-1]
def curv(P):
    L=np.linalg.norm(np.roll(P,-1,0)-P,axis=1).mean()
    a=np.roll(P,-1,0)-P;b=P-np.roll(P,1,0)
    an=np.arctan2(b[:,0]*a[:,1]-b[:,1]*a[:,0],(a*b).sum(1));return an/L
def make(seed,length,twist):
    for tr in range(600):
        r=np.random.default_rng(seed*1000+tr)
        n=r.integers(9,14);pts=r.random((n,2))*[1.0,r.uniform(.5,.9)]
        from scipy.spatial import ConvexHull
        H=pts[ConvexHull(pts).vertices];o=[]
        for i in range(len(H)):
            a,b=H[i],H[(i+1)%len(H)];o.append(a);L=np.linalg.norm(b-a)
            if L>.18:
                k=2 if (twist>.7 and L>.45) else 1
                for j in range(k):
                    m=a+(b-a)*(j+1)/(k+1);nrm=np.array([-(b-a)[1],(b-a)[0]])/L
                    o.append(m+nrm*L*twist*r.uniform(.05,.85)*(1 if j%2==0 else -.25))
        P=np.array(o)
        tck,_=splprep(np.r_[P,P[:1]].T,s=0,per=True);P=np.array(splev(np.linspace(0,1,1600,endpoint=False),tck)).T
        P,L=resample(P,int(length/5));P*=length/L
        rmin=38 if twist>.8 else 48
        for it in range(900):
            k=np.abs(curv(P));bad=k>1/rmin
            if not bad.any():break
            w=np.convolve(np.r_[bad[-6:],bad,bad[:6]].astype(float),np.ones(13)/13,'same')[6:-6]
            M=(np.roll(P,1,0)+np.roll(P,-1,0))/2;P=P+(M-P)*np.clip(w*2,0,1)[:,None]*.9
            if it%60==59:P,L=resample(P,len(P));P*=length/L
        P,L=resample(P,int(length/5));P*=length/L
        k=np.abs(curv(P))
        if (k>1/(rmin*.88)).any():continue
        D=np.linalg.norm(P[:,None]-P[None],axis=2);n=len(P);ii=np.arange(n);sep=np.abs(ii[:,None]-ii[None]);sep=np.minimum(sep,n-sep)*5
        if D[(sep>170)].min()<78:continue
        # rotate the start to the longest straight, 60% into it
        st=k<1/260;best=(0,0);cur=0
        for i in range(2*n):
            cur=cur+1 if st[i%n] else 0
            if min(cur,n)>best[0]:best=(min(cur,n),i%n)
        if best[0]*5<190:continue
        s0=(best[1]-int(best[0]*.55))%n
        P=np.roll(P,-s0,0);P-=P[0]
        d=P[1]-P[0];an=np.arctan2(d[0],-d[1]);c,s=np.cos(-an),np.sin(-an)
        P=P@np.array([[c,s],[-s,c]])
        return P,tr
    raise SystemExit("no layout for seed %d"%seed)
out=['class_name TrackLayouts','extends RefCounted','## Generated by tools/make_tracks.py. Do not edit by hand.','','const ALL := [']
prev=[]
for (id,title,place,theme,seed,length,twist,hills,by,hw,zones,weather,tod,laps,nr) in T:
    P,tr=make(seed,length,twist);n=len(P);r=np.random.default_rng(seed)
    t=np.arange(n)/n*2*np.pi
    y=sum(r.uniform(.3,1)/(h)*np.sin(h*t+r.uniform(0,6.28)) for h in (1,2,3,4));y=(y-y.min())/(np.ptp(y)+1e-9)*hills
    for _ in range(200):
        sl=np.abs(np.roll(y,-1)-y)/5
        if sl.max()<.085:break
        y=(np.roll(y,1)+2*y+np.roll(y,-1))/4;y=np.convolve(np.r_[y[-9:],y,y[:9]],np.ones(19)/19,'same')[9:-9]
    # flat start area
    w=np.clip(np.minimum(np.arange(n),n-np.arange(n))*5/120,0,1);w=w*w*(3-2*w);y=y*w+y[0]*(1-w);y=y-y.min()+by
    k=curv(P);ka=np.abs(k)
    step=7;idx=np.arange(0,n,step)
    pts=", ".join("[%.1f, %.1f, %.1f, %.1f]"%(P[i,0],y[i],P[i,1],hw) for i in idx)
    # ramps on straights: 16 m before, 130 m after must be nearly straight and not climb
    cand=[i for i in range(12,n-40) if ka[np.arange(i-4,i+27)%n].max()<1/330 and (y[(i+20)%n]-y[i])<3.0]
    ramps=[];lastd=-999
    for i in r.permutation(cand) if len(cand) else []:
        if len(ramps)>=nr:break
        if all(min(abs(i-j),n-abs(i-j))*5>330 for j,_ in ramps):ramps.append((i,None))
    ramps.sort()
    rs=[];
    for q,(i,_) in enumerate(ramps):
        roll=[0,1,-1][q%3];lat=(1 if q%2 else -1)*hw*.38
        rs.append("[%.4f, %.1f, 4.2, 14.0, %.2f, %d]"%(i/n,lat,1.5 if roll else 1.3,roll))
    zn=zones.split();cuts=[0,.27,.5,.74,1]
    zs=["[\"%s\", %.3f, %.3f]"%(zn[a],cuts[a],cuts[a+1]) for a in range(4)]
    # tunnels and bridges only on gentle parts and at most 420 m
    fz=[]
    for a in range(4):
        z=zn[a];f0,f1=cuts[a],cuts[a+1]
        if z in("tunnel","bridge"):
            wl=int((360 if z=="tunnel" else 400)/5);i0,i1=int(f0*n),int(f1*n)
            bi=min(range(i0,max(i0+1,i1-wl)),key=lambda q:ka[q:q+wl].sum())
            nb=zn[a-1];g0,g1=bi/n,min((bi+wl)/n,f1)
            fz+=[[nb,f0,g0],[z,g0,g1],[nb,g1,f1]]
        else:fz.append([z,f0,f1])
    zs=", ".join('["%s", %.4f, %.4f]'%tuple(z) for z in fz if z[2]-z[1]>.004)
    rr=[x[0]/n for x in ramps]
    bt=[];m=int(length/230)
    for q in range(m):
        f=(q+.6)/m
        if any(-.01<f-g<.035 for g in rr):continue
        bt.append("[%.4f, %.1f]"%(f,[-.4,.35,0,.45,-.3][q%5]*hw))
    out.append('	{"id": "%s", "title": "%s", "place": "%s", "theme": "%s", "laps": %d, "weather": "%s", "tod": "%s",\n		"zones": [%s],\n		"ramps": [%s],\n		"bottles": [%s],\n		"points": [%s]},'%(id,title,place,theme,laps,weather,tod,zs,", ".join(rs),", ".join(bt),pts))
    print("%-13s try %3d len %4d minR %3.0f dy %3.0f slope %.3f ramps %d pts %d"%(id,tr,length,1/ka.max(),np.ptp(y),(np.abs(np.roll(y,-1)-y)/5).max(),len(rs),len(idx)));prev.append((title,P,fz))
out.append(']');open('scripts/core/track_layouts.gd','w').write("\n".join(out)+"\n")
from PIL import Image,ImageDraw
im=Image.new('RGB',(1540,960),(14,16,28));d=ImageDraw.Draw(im)
for q,(t,P,_) in enumerate(prev):
    ox,oy=q%7*220+110,q//7*320+165;s=190/np.ptp(P,axis=0).max()*1.0;c=(P.max(0)+P.min(0))/2;Q=[(ox+(a-c[0])*s,oy+(b-c[1])*s) for a,b in P]
    d.line(Q+[Q[0]],fill=(255,176,0),width=4);d.ellipse([Q[0][0]-5,Q[0][1]-5,Q[0][0]+5,Q[0][1]+5],fill='white');d.text((ox-60,oy-150),t,fill='white')
im.save('/tmp/tracks.png')
