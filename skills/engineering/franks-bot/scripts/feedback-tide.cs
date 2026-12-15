using System;
using System.IO;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace FrankTide
{
    // All drawing coordinates are device independent. The overlay host owns monitor scaling.
    public abstract class Surface : FrameworkElement
    {
        protected static T Fixed<T>(T value) where T : Freezable
        {
            value.Freeze();
            return value;
        }

        protected static Color Tint(string value)
        {
            return (Color)ColorConverter.ConvertFromString(value);
        }

        protected static Brush Ink(string value)
        {
            return Fixed(new SolidColorBrush(Tint(value)));
        }

        protected static Brush Gradient(double angle, params string[] colors)
        {
            var stops = new GradientStopCollection();
            for (int i = 0; i < colors.Length; i++)
                stops.Add(new GradientStop(Tint(colors[i]), (double)i / (colors.Length - 1)));
            return Fixed(new LinearGradientBrush(stops, angle));
        }

        protected static Brush Glow(string color)
        {
            var center = Tint(color);
            var edge = center;
            edge.A = 0;
            return Fixed(new RadialGradientBrush(center, edge));
        }

        private static readonly Brush Pearl = Gradient(85, "#FFFDE6", "#FFBF35", "#DB7009", "#FFF399");
        private static readonly Brush Shine = Glow("#CC8EFFFF");
        protected static void Bead(DrawingContext dc, double x, double y, double r)
        {
            dc.DrawEllipse(Pearl, new Pen(Brushes.LemonChiffon, .46), new Point(x,y), r,r);
            dc.DrawEllipse(Brushes.White, null, new Point(x-.26*r,y-.48*r), .35*r,.24*r);
        }

        protected static void Glint(DrawingContext dc, double x, double y, double spread)
        {
            var p = new Point(x,y);
            dc.DrawEllipse(Shine, null, p, spread, 2.3);
            dc.DrawEllipse(Brushes.White, null, p, 1.8, .55);
            dc.DrawEllipse(Brushes.White, null, p, .51, 1.35);
        }
    }

    public sealed class Capsule : Surface
    {
        private enum Mood { Active, Wait, Done, Error }
        private static readonly Brush[] Accents = {
            Ink("#37F4FF"), Ink("#FFD174"), Ink("#5DFFBE"), Ink("#FF887C")
        };
        private static readonly Brush Glass = Gradient(90, "#FA244153", "#F9061B2D", "#FA041323", "#FC093042");
        private static readonly Pen Rim = Fixed(new Pen(Gradient(90, "#E4FFFF", "#59819D", "#1E4864", "#90FDFF"), .96));
        private static readonly Pen Inner = Fixed(new Pen(Gradient(90,"#548AE6FB","#1606405A","#5071E6FF"),.75));
        private static readonly Pen Divider = Fixed(new Pen(Ink("#82C7E9FC"),.83));
        private static readonly Brush Cyan = Glow("#8035DBEF");
        private static readonly Brush Top = Glow("#ADDEFFFF");
        private static readonly Geometry Check = Fixed(Geometry.Parse("M345.1,21.1 L348.1,24.1 L353.1,18.5"));
        private static readonly Rect Body = new Rect(.5,.5,439,43);
        private readonly BitmapSource[] faces = new BitmapSource[4];
        private Mood mood;
        private double t;

        public Capsule(string atlas)
        {
            RenderOptions.SetBitmapScalingMode(this, BitmapScalingMode.HighQuality);
            using (var stream = File.OpenRead(atlas))
            {
                var sheet = BitmapFrame.Create(stream, BitmapCreateOptions.None, BitmapCacheOption.OnLoad);
                int side = sheet.PixelWidth / 2;
                for (int i = 0; i < faces.Length; i++)
                    faces[i] = Fixed(new CroppedBitmap(sheet, new Int32Rect(i % 2 * side, i / 2 * side, side, side)));
            }
        }

        public void Update(string phase, double seconds, bool reduced)
        {
            Mood next;
            switch (phase)
            {
                case "wait": case "fallback": case "cancel": next = Mood.Wait; break;
                case "success": next = Mood.Done; break;
                case "failure": next = Mood.Error; break;
                default: next = Mood.Active; break;
            }
            double time = reduced || next == Mood.Done || next == Mood.Error || phase == "cancel" ? 0 : seconds;
            if (mood == next && t == time) return;
            t = time;
            mood = next;
            InvalidateVisual();
        }

        protected override void OnRender(DrawingContext dc)
        {
            var ink = Accents[(int)mood];
            dc.DrawRoundedRectangle(Glass, Rim, Body, 21.5,21.5);
            dc.DrawRoundedRectangle(null, Inner, new Rect(2,1.7,436,40.6), 20.3,20.3);
            dc.DrawEllipse(Cyan,null,new Point(36,22),32,21);
            dc.DrawEllipse(Top,null,new Point(46,1.2),28,1.15);
            dc.DrawEllipse(Top,null,new Point(397,1.2),26,1.15);
            dc.DrawLine(Divider,new Point(163,13),new Point(163,29));
            DrawWater(dc,ink);
            dc.DrawImage(faces[(int)mood],new Rect(15,1.65+.56*Math.Sin(3*t),39,39));
            Bead(dc,54,9+.74*Math.Sin(3*t+.55),2.6);
            DrawActivity(dc,ink);
        }

        private void DrawWater(DrawingContext dc, Brush ink)
        {
            for (int i = 0; i < 3; i++)
            {
                var wave = new StreamGeometry();
                using (var path = wave.Open())
                {
                    path.BeginFigure(new Point(9,37),false,false);
                    for (int x = 13; x < 430; x += 4)
                    {
                        double y = 40.35 + 1.16*Math.Sin(.057*x + 2.6*t + i*2)
                            + .82*Math.Sin(.096*x - 2*t + i*.8) + .35*Math.Cos(.15*x + 3*t + i);
                        path.LineTo(new Point(x,y),true,true);
                    }
                    path.LineTo(new Point(431,37),true,true);
                }
                wave.Freeze();
                dc.PushOpacity(i == 0 ? .83 : .46);
                dc.DrawGeometry(null,new Pen(ink,i == 0 ? .94 : .65),wave);
                dc.Pop();
            }
            double glint = 230 + 158*Math.Sin(t*1.06+.4);
            dc.DrawEllipse(ink,null,new Point(glint,41.9),5,.6);
            Glint(dc,glint,40.7+Math.Sin(2.7*t),24);
        }

        private void DrawActivity(DrawingContext dc, Brush ink)
        {
            if (mood == Mood.Active)
            {
                for (int i=-2; i<=2; i++) {
                    double h = 5 + (.5+.5*Math.Cos(t*6.6-i*1.1))*(9-Math.Abs(i)*2);
                    dc.DrawRoundedRectangle(ink,null,new Rect(347.5+6.35*i,21.5-h/2,3,h),1.5,1.5);
                }
                return;
            }
            if (mood == Mood.Wait)
            {
                for (int i=-1; i<=1; i++)
                    dc.DrawEllipse(ink,null,new Point(349+6.6*i,21.5-1.75*Math.Sin(t*6-i*1.5)),1.8,1.8);
                return;
            }
            dc.DrawEllipse(null,new Pen(ink,1.2),new Point(349,21.5),8.4,8.4);
            var pen = new Pen(ink,1.75) { StartLineCap=PenLineCap.Round, EndLineCap=PenLineCap.Round };
            if (mood == Mood.Done) dc.DrawGeometry(null,pen,Check);
            else {
                dc.DrawLine(pen,new Point(349,17.5),new Point(349,22));
                dc.DrawEllipse(ink,null,new Point(349,25.4),1,1);
            }
        }
    }

    public sealed class Halo : Surface
    {
        private static readonly Pen Outline = Fixed(new Pen(Ink("#E002254B"),3));
        private static readonly Pen Blue = Fixed(new Pen(Gradient(64,"#079FFD","#27ECFF","#005AFF","#44F6FF"),1.76));
        private static readonly Pen Lip = Fixed(new Pen(Ink("#DBD8FFFF"),.64));
        private static readonly Point Center = new Point(18,18);
        private double t;
        private double radius = 16;

        public void Update(double seconds, double clickAge, bool reduced)
        {
            double time = reduced ? 0 : seconds;
            double r = reduced ? 16 : 16-3.8*Math.Max(0,1-clickAge/.16);
            if (t == time && radius == r) return;
            radius = r;
            t = time;
            InvalidateVisual();
        }

        protected override void OnRender(DrawingContext dc)
        {
            dc.DrawEllipse(null,Outline,Center,radius,radius);
            dc.DrawEllipse(null,Blue,Center,radius,radius);
            dc.DrawEllipse(null,Lip,Center,radius+1.34,radius+1.34);
            double angle = -.8+.17*Math.Sin(3*t);
            Bead(dc,18+radius*Math.Cos(angle),18+radius*Math.Sin(angle),2.12);
            Glint(dc,18-.62*radius,18-.785*radius,4);
            Glint(dc,18-.3*radius,18+.954*radius,4);
            dc.DrawEllipse(Blue.Brush,null,new Point(18-.76*radius,18+.34*radius),1.18,1.18);
        }
    }

    // Separate transient surface keeps the permanent pointer window at 36 DIPs.
    public sealed class Wake : Surface
    {
        private static readonly Pen Ripple = Fixed(new Pen(Ink("#159EFF"),1.55));
        private static readonly Pen Light = Fixed(new Pen(Ink("#92FFFF"),.87));
        private static readonly Brush Tail = Gradient(0,"#00419EFF","#1879FE","#9EFFFF");
        private Vector direction;
        private double age;
        private Point? previous;
        private Point click;
        private Vector rippleOffset;
        private double previousTime;

        public bool Track(int x, int y, double scale, double seconds, double clickAge)
        {
            var current = new Point(x,y);
            Vector delta = (previous.GetValueOrDefault(current) - current) / scale;
            previous = current;
            double dt = seconds - previousTime;
            previousTime = seconds;
            if (dt > .25 || delta.Length > 420) direction = new Vector();
            else if (delta.Length > 2) direction = delta * Math.Min(2.3,66/delta.Length);
            else direction *= Math.Exp(-dt*12);
            age = clickAge;
            if (age == 0) click = current;
            rippleOffset = (click - current) / scale;
            if (rippleOffset.Length > 32) age = 1;
            if (age >= .49 && direction.Length < 19) return false;
            InvalidateVisual();
            return true;
        }

        protected override void OnRender(DrawingContext dc)
        {
            if (age < .49)
            {
                var origin = new Point(72,72) + rippleOffset;
                double u = Math.Max(0,(age-.06)/.43);
                dc.PushOpacity((1-u)*(1-u));
                for (int i=0; i<2; i++) {
                    double r = 13+(26-i*7)*Math.Sqrt(u);
                    dc.DrawEllipse(null,Ripple,origin,r,r);
                    dc.DrawEllipse(null,Light,origin,r-.93,r-.93);
                }
                dc.Pop();
            }
            double length = direction.Length;
            if (length < 19) return;
            dc.PushTransform(new TranslateTransform(72,72));
            dc.PushTransform(new RotateTransform(Math.Atan2(-direction.Y,-direction.X)*180/Math.PI));
            dc.PushOpacity(Math.Min(1,(length-19)/24));
            for (int i=0; i<2; i++) {
                var tail = new StreamGeometry();
                using (var path = tail.Open()) {
                    path.BeginFigure(new Point(-length,3),false,false);
                    path.BezierTo(new Point(-length*.72,6-i*10),new Point(-25,-7+i*11),new Point(-16,0),true,true);
                }
                dc.DrawGeometry(null,new Pen(Tail,i == 0 ? 1.8 : .82),tail);
            }
            dc.Pop();
            dc.Pop();
            dc.Pop();
        }
    }
}
