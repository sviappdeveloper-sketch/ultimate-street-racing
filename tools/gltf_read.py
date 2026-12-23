"""Plain glTF reader: world-space parts at rest pose, skins included. Game axes later."""
import json,struct,numpy as np,os
CT={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'};NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def load(path):
    if path.endswith('.glb'):
        d=open(path,'rb').read();n=struct.unpack('<I',d[12:16])[0];j=json.loads(d[20:20+n]);bins=[d[28+n:]]
    else:
        j=json.load(open(path));bins=[open(os.path.join(os.path.dirname(path),next(f for f in os.listdir(os.path.dirname(path)) if f.endswith('.bin') and (f==b.get('uri') or f[:-4]==os.path.basename(path)[:-5]))),'rb').read() for b in j['buffers']]
    def acc(i):
        a=j['accessors'][i];t=np.dtype(CT[a['componentType']]);c=NC[a['type']]
        if 'bufferView' not in a: return np.zeros((a['count'],c))
        v=j['bufferViews'][a['bufferView']];o=v.get('byteOffset',0)+a.get('byteOffset',0);st=v.get('byteStride') or t.itemsize*c
        raw=np.frombuffer(bins[v['buffer']],'u1',count=st*(a['count']-1)+t.itemsize*c,offset=o)
        idx=np.arange(a['count'])[:,None]*st+np.arange(t.itemsize*c)[None]
        x=raw[idx].copy().view(t).reshape(a['count'],c).astype('f8' if a['componentType']==5126 else 'i8')
        if a.get('normalized'): x=x/np.iinfo(t).max
        return x
    N=j['nodes'];W=[None]*len(N);par={c:i for i,n in enumerate(N) for c in n.get('children',[])}
    def loc(n):
        if 'matrix' in n: return np.array(n['matrix'],float).reshape(4,4).T
        m=np.eye(4);x,y,z,w=n.get('rotation',[0,0,0,1])
        r=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
        m[:3,:3]=r*np.array(n.get('scale',[1,1,1]));m[:3,3]=n.get('translation',[0,0,0]);return m
    def world(i):
        if W[i] is None: W[i]=(world(par[i]) if i in par else np.eye(4))@loc(N[i])
        return W[i]
    def full(i):
        s=[]
        while i is not None: s.append(N[i].get('name','')); i=par.get(i)
        return '/'.join(s[:4])
    out=[]
    for i,n in enumerate(N):
        if 'mesh' not in n: continue
        M=np.repeat(world(i)[None],1,0)
        for p in j['meshes'][n['mesh']]['primitives']:
            if p.get('mode',4)!=4: continue
            A=p['attributes'];V=acc(A['POSITION']);Nn=acc(A['NORMAL']) if 'NORMAL' in A else None
            T=(acc(p['indices']).reshape(-1) if 'indices' in p else np.arange(len(V))).reshape(-1,3).astype(int)
            if 'skin' in n and 'JOINTS_0' in A:
                s=j['skins'][n['skin']];ib=acc(s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
                J=np.stack([world(q)@ib[k] for k,q in enumerate(s['joints'])]);w=acc(A['WEIGHTS_0']);w=w/np.maximum(w.sum(1,keepdims=True),1e-9)
                m=np.einsum('vk,vkab->vab',w,J[acc(A['JOINTS_0']).astype(int)])
            else: m=np.repeat(M,len(V),0)
            P=np.einsum('vab,vb->va',m[:,:3,:3],V)+m[:,:3,3]
            if np.linalg.det(m[0][:3,:3])<0: T=T[:,::-1]
            Q=None
            if Nn is not None:
                Q=np.einsum('vab,vb->va',np.linalg.inv(m[:,:3,:3]).transpose(0,2,1),Nn);Q/=np.maximum(np.linalg.norm(Q,axis=1,keepdims=True),1e-9)
            mat=j['materials'][p['material']].get('name','') if 'material' in p else ''
            mm=j['materials'][p['material']] if 'material' in p else {}
            out.append(dict(node=full(i),mat=mat,V=P,N=Q,T=T,col=mm.get('pbrMetallicRoughness',{}).get('baseColorFactor'),em=mm.get('emissiveFactor')))
    return out
if __name__=='__main__':
    import sys
    for f in sys.argv[1:]:
        ps=load(f);mn=np.min([p['V'].min(0) for p in ps],0);mx=np.max([p['V'].max(0) for p in ps],0)
        print('##',f,len(ps),mn.round(2),mx.round(2))
        by={}
        for p in ps: by.setdefault(p['mat'],[]).append(p)
        for k,v in by.items(): print('  %-24s n%3d tris %6d'%(k,len(v),sum(len(p['T']) for p in v)),np.min([p['V'].min(0) for p in v],0).round(2),np.max([p['V'].max(0) for p in v],0).round(2),v[0]['col'] and np.round(v[0]['col'],2).tolist(),v[0]['node'][:50])
