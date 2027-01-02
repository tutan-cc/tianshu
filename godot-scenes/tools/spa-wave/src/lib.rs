use godot::prelude::*;
use symplect3d::{field::WaveField, glam::Vec2};

struct SpaExtension;
#[gdextension]
unsafe impl ExtensionLibrary for SpaExtension {}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct SpaWave {
    base: Base<RefCounted>,
}
const W: usize = 68;
const H: usize = 52;
const DX: f32 = 0.008;

#[godot_api]
impl SpaWave {
    // Metres, seconds. A negative age marks an inactive ankle.
    #[func]
    fn surface(&self, time: f32, ages: Vector2, sign: Vector2) -> PackedByteArray {
        let base = WaveField { amplitude:0.00065, wavelength:0.146,
            speed:0.073, direction:Vec2::new(0.72,0.54) }.at_time(time);
        let mut ring = [[0f32;128];2];
        for (i,(age,dir)) in [(ages.x,sign.x),(ages.y,sign.y)].into_iter().enumerate() {
            if !(0.0..2.0).contains(&age) { continue; }
            let frame = WaveField {amplitude:0.0048*dir, wavelength:0.104,
                speed:0.39, direction:Vec2::X}.at_time(age);
            for (k,h) in ring[i].iter_mut().enumerate(){
                let r=k as f32*0.005;
                let front=(r-0.045-age*0.39)/0.084;
                *h=frame.height(Vec2::new(r,0.0))*(-front*front-1.35*age).exp()*(age*19.0).min(1.0);
            }
        }
        let mut z=[0f32; W*H];
        for (i,h) in z.iter_mut().enumerate(){
            let p=Vec2::new((i%W) as f32-33.5,(i/W) as f32-25.5)*DX;
            *h=base.height(p);
            for (curve,x) in ring.iter().zip([-0.094,0.094]){
                let d=p.distance(Vec2::new(x,-0.083))*200.0;
                let n=d as usize;
                *h+=curve[n]+(curve[n+1]-curve[n])*d.fract();
            }
        }
        let mut pixels=[0u8;W*H*4];
        for (i,v) in pixels.chunks_exact_mut(4).enumerate(){
            let enc=|x:f32| (127.5+127.5*x).round() as u8;
            let l=if i%W==0 {i}else{i-1};
            let r=if i%W==W-1 {i}else{i+1};
            v[0]=enc((z[l]-z[r])/(2.0*DX*0.32));
            v[1]=enc((z[i.saturating_sub(W)]-z[(i+W).min(W*H-1)])/(2.0*DX*0.32));
            v[2]=enc(z[i]/0.007);
            v[3]=255;
        }
        PackedByteArray::from(&pixels[..])
    }
}
