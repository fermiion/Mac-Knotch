using System;

namespace Knotch;

// Sample the damped spring in real time so frame rate doesn't change the motion.
// A reversal starts at the previous frame's position and velocity.
internal readonly record struct ShelfSpring(double From, double Target, double Velocity, double Response, double Damping)
{
    public (double Position, double Velocity) At(double seconds)
    {
        double omega = 2 * Math.PI / Response;
        double decay = Damping * omega, frequency = omega * Math.Sqrt(1 - Damping * Damping);
        double x = From - Target, y = (Velocity + decay * x) / frequency;
        var (sin, cos) = Math.SinCos(frequency * seconds);
        double scale = Math.Exp(-decay * seconds), offset = x * cos + y * sin;
        return (Target + scale * offset, scale * (frequency * (y * cos - x * sin) - decay * offset));
    }
}
