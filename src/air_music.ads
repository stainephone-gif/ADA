with Score;
package Air_Music is
   type Reading is record
      Feet, Track, Lat, Lon : Float;
   end record;
   function Read_At (Time : Float) return Reading;
   type Note_Set is array (Score.Pitch) of Boolean;
   type Event is record
      Turn, Gain : Float;
      Meter, Beat : Positive;
      Notes : Note_Set;
   end record;
   function At_Step (Step : Natural) return Event;
   procedure Render_Audio (Path : String);
end Air_Music;
