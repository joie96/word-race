"""Short procedural transition sounds for a powered jump and completed roll."""
from sound import *

if __name__=="__main__":
    s=t(.79)
    hiss=noise(len(s),650,6100)*np.exp(-5.3*s)
    throw=sin(tau*(124*s+211*s*s-143*s*s*s))*np.exp(-4*s)
    sub=sin(tau*(56*s-8*np.exp(-22.*s)))*np.exp(-11*s)
    write('launch',.32*hiss+.51*throw+.72*sub)
    s=t(.59)
    crack=noise(len(s),2900,13600)*np.exp(-32*s)
    sparkle=sum(sin(tau*(f*s-.72*np.exp(-36*s)))*np.exp(-(7+j*3)*s) for j,f in enumerate((832,1250,1664)))
    write('trick',.18*crack+.34*sparkle+.07*noise(len(s),280,4000)*np.exp(-6*s))

    # A two-note mechanical latch followed by the falling resonant field.
    s=t(.79)
    bell=sum(sin(tau*(f*s-.35*np.exp(-56*s)))*np.exp(-7*s) for f in (650.,975.,1304.))
    overtone=sum(sin(tau*f*s)*np.exp(-5.3*s) for f in (867.,1734.))
    write("wheel",bell*.28+np.roll(overtone,round(rate*.115))*.43
          +noise(len(s),2800,6600)*.09*np.exp(-6.*s)+.3*sin(tau*(375*s-160*s*s))*np.exp(-4*s))
    s=t(.34)
    write("field",noise(len(s),390,3200)*np.exp(-17*s)*.41
          +.55*sin(tau*(78*s-1.6*np.exp(-50*s)))*np.exp(-13*s)
          +.21*sin(tau*240*s)*np.exp(-10*s))
    s=t(1.13)
    chord=sum(np.roll(sin(tau*(f*s-.31*np.exp(-32.*s)))*np.exp(-5.5*s),round(rate*.067*i)) for i,f in enumerate((220,330,440,554,660,880)))
    write("surge",.48*chord+.27*noise(len(s),440,8900)*np.exp(-2.*s)*np.minimum(s*13,1)
          +.42*sin(tau*(71*s+63*s*s))*np.exp(-3.29*s))

    # Separate signatures for a hollow channelizer and a weighted stop.
    s=t(.32)
    tube=noise(len(s),320,2600)*np.exp(-45*s)
    bend=sin(tau*(145*s-.274*np.exp(-42*s)))*np.exp(-27*s)
    snap=np.exp(-np.maximum(0,s-.081)*48.)*(s>.081)
    write("pylon",tube+.95*bend+snap*(.39*noise(len(s),760,4400)+.62*sin(tau*223.*s)))
    s=t(.57)
    weight=sin(tau*(53*s-1.6*np.exp(-45.*s)))*np.exp(-15*s)
    plastic=noise(len(s),70,890)*np.exp(-21*s)
    edge=noise(len(s),2300,13700)*np.exp(-35*s)
    latch=np.roll(edge,round(rate*.025))*.48+np.roll(edge,round(rate*.078))*.3
    write("thud",.69*plastic+.94*weight+edge*.43+latch*.61)
