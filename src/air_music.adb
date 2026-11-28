with Ada.Numerics.Elementary_Functions;
with Ada.Streams.Stream_IO;
with Radar;
package body Air_Music is
   use Ada.Numerics.Elementary_Functions;
   Events : array (0 .. Score.Degrees - 1) of Event;
   function At_Step (Step : Natural) return Event is (Events (Step));

   function Signed_Turn (Change : Float) return Float is
     (Change - 360.0 * Float'Floor ((Change + 180.0) / 360.0));

   function Read_At (Time : Float) return Reading is
      use Radar;
   begin
      for I in Points'First + 1 .. Points'Last loop
         if Float (Points (I).Time) >= Time then
            declare
               A : Observation renames Points (I-1);
               B : Observation renames Points (I);
               F : constant Float := (Time-Float (A.Time))/Float (B.Time-A.Time);
               H : constant Float := Float (A.Track) + F * Signed_Turn (Float (B.Track-A.Track));
            begin
               return (Float (A.Feet) + F * Float (B.Feet-A.Feet),
                       H-360.0*Float'Floor (H/360.0), A.Lat+F*(B.Lat-A.Lat), A.Lon+F*(B.Lon-A.Lon));
            end;
         end if;
      end loop;
      raise Constraint_Error with "outside radar excerpt";
   end Read_At;

   function Meter_For (Turn, Rise : Float) return Positive is
     (if abs Turn >= 6.0 then 5 elsif abs Rise >= 65.0 then 3 else 4);

   procedure Strike (E : in out Event; Note : Score.Pitch) is
   begin
      E.Notes (Note) := True;
   end Strike;

   procedure Arrange is
      Beat, Meter : Positive := 1;
      Turn : Float := 0.0;
      Pins : constant Score.Pin_Array := Score.Pins;
   begin
      for I in Events'Range loop
         declare
            T : constant Float := Float (I) * 0.5;
            Now : constant Reading := Read_At (T);
            Previous : constant Reading := Read_At (T - 8.0);
            E : Event renames Events (I);
         begin
            if Beat = 1 then
               Turn := Signed_Turn (Now.Track - Previous.Track);
               Meter := Meter_For (Turn, Now.Feet - Previous.Feet);
            end if;
            E := (Turn, 0.46, Meter, Beat, [others => False]);
            if Beat = 1 then
               E.Gain := 1.0;
            elsif Meter = 5 and Beat = (if Turn > 0.0 then 3 else 4) then
               E.Gain := 0.76;
            end if;
            for Pin of Pins loop
               if Natural (Pin.At_Degree) = I then
                  Strike (E, Pin.Note);
               end if;
            end loop;
            Beat := Beat mod Meter + 1;
         end;
      end loop;
   end Arrange;

   procedure Render_Audio (Path : String) is
      use Ada.Streams;
      package IO renames Stream_IO;
      F : IO.File_Type;
      Rate : constant := 44100;
      Half : constant := Rate / 2;
      type Buffer is array (0 .. 2 * Half - 1) of Float;
      Voices : array (Score.Pitch) of Buffer;
      Mix : Buffer := [others => 0.0];
      Bytes : Stream_Element_Array (1 .. Half * 2);
   begin
      for P in Voices'Range loop
         for I in Buffer'Range loop
            declare
               T : constant Float := Float (I) / Float (Rate);
               A : constant Float := 6.2831853 * Score.Frequency (P) * T;
            begin
               Voices (P)(I) := Float'Min (1.0, T*700.0) * Exp (-7.0*T)
                 * (Sin (A) + 0.2*Sin (2.01*A)*Exp (-12.0*T));
            end;
         end loop;
      end loop;
      IO.Create (F, IO.Out_File, Path);
      for E of Events loop
         for P in E.Notes'Range loop
            if E.Notes (P) then
               for I in Buffer'Range loop
                  Mix (I) := Mix (I) + Voices (P)(I) * E.Gain;
               end loop;
            end if;
         end loop;
         for I in 0 .. Half-1 loop
            declare
               V : constant Integer := Integer (12000.0*Mix (I)/(1.0+0.4*abs Mix (I))) mod 65536;
               J : constant Stream_Element_Offset := Stream_Element_Offset (I*2+1);
            begin
               Bytes (J) := Stream_Element (V mod 256);
               Bytes (J+1) := Stream_Element (V/256);
               Mix (I) := Mix (I+Half);
               Mix (I+Half) := 0.0;
            end;
         end loop;
         IO.Write (F, Bytes);
      end loop;
      IO.Close (F);
   end Render_Audio;
begin
   Arrange;
end Air_Music;
