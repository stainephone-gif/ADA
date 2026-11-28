with Ada.Numerics.Elementary_Functions;
with Ada.Strings.Fixed;
with Air_Music;
with Bernoulli;
with Canvas;
with Score;
with Type_Faces;

package body Box is
   use Canvas, Type_Faces, Air_Music;
   use Ada.Numerics.Elementary_Functions;
   Paper : constant Color := Hex (16#ECE8E3#);
   Ink   : constant Color := Hex (16#181818#);
   Grid  : constant Color := Hex (16#BBB5AE#);
   Red   : constant Color := Hex (16#EC4935#);
   Light : constant Color := Hex (16#B9B7B1#);

   function Img (N : Integer) return String is
     (Ada.Strings.Fixed.Trim (Integer'Image (N), Ada.Strings.Both));

   procedure Line (X,Y,U,V : Float; C : Color; Radius : Float := 0.8) is
      N : constant Positive := Positive'Max (1, Integer (Float'Max (abs (U-X), abs (V-Y))));
   begin
      for I in 0 .. N loop
         Disc (X+(U-X)*Float(I)/Float(N), Y+(V-Y)*Float(I)/Float(N), Radius, C);
      end loop;
   end Line;

   function Map_X (R : Reading) return Float is (498.0 + (R.Lon-37.0)*2500.0);
   function Map_Y (R : Reading) return Float is (440.0 - (R.Lat-55.98)*4450.0);

   procedure Map (T : Float; R : Reading) is
      X : constant Float := Map_X (R);
      Y : constant Float := Map_Y (R);
      A : constant Float := R.Track * 0.017453293;
      DX : constant Float := Sin (A);
      DY : constant Float := -Cos (A);
      Prev : Reading := Read_At (0.0);
   begin
      for I in 0 .. 9 loop
         V_Line (50.0+Float(I)*96.0, 150.0, 739.0, Grid, 0.4);
      end loop;
      for I in 0 .. 5 loop
         H_Line (50.0, 1000.0, 189.0+Float(I)*100.0, Grid, 0.4);
      end loop;
      for I in 1 .. 180 loop
         declare
            P : constant Reading := Read_At (Float(I));
         begin
            Line (Map_X (Prev), Map_Y (Prev), Map_X(P), Map_Y(P),
                  (if Float(I) <= T then Red else Grid), 2.3);
            Prev := P;
         end;
      end loop;
      H_Line (50.0, 1000.0, Y, Ink, 0.38);
      V_Line (X, 150.0, 739.0, Ink, 0.38);
      Ring (X,Y,48.0,1.0,Ink);
      Ring (X,Y,37.0,5.0,Red);
      Ring (X,Y,25.0,3.0,Red);
      --  Aircraft silhouette in track coordinates.
      Line (X-13.0*DX,Y-13.0*DY,X+17.0*DX,Y+17.0*DY,Ink,3.0);
      for Side in -1 .. 1 loop
         if Side /= 0 then
            Line (X+4.0*DX,Y+4.0*DY,X-6.0*DX+Float(Side)*14.0*DY,
                  Y-6.0*DY-Float(Side)*14.0*DX,Ink,2.2);
         end if;
      end loop;
      Draw (Meta, 58.0, 171.0, "FLIGHTRADAR24   /   АРХИВ", Ink);
      Draw_Right (Meta, 994.0, 171.0, "СЕВЕР", Ink);
      Draw (Title, 58.0, 730.0, Img(Integer(R.Feet)) & " ft    " &
            Img(Integer(R.Track) mod 360) & "°", Ink);
   end Map;

   function Energy (E : Event) return Float is
   begin
      for On_Pin of E.Notes loop
         if On_Pin then return E.Gain; end if;
      end loop;
      return 0.0;
   end Energy;

   procedure Draw (Position : Float) is
      Step : constant Natural := Natural (Float'Floor (Position));
      T : constant Float := Position*0.5;
      R : constant Reading := Read_At (T);
      E : constant Event := At_Step (Step);
      Name : constant String := (if E.Meter=5 then
            (if E.Turn>0.0 then "Правый поворот" else "Левый поворот")
         elsif E.Meter=3 then "Изменение высоты" else "Прямой полёт");
      Grouping : constant String := (if E.Meter=5 then
         (if E.Turn>0.0 then "2 + 3" else "3 + 2") else "");
      N : Bernoulli.Index := 0;
      Minute : constant Natural := 36 + Integer(Float'Floor(T))/60;
      Sec : constant Natural := Integer(Float'Floor(T)) mod 60;
      function Two (I : Natural) return String is ((if I<10 then "0" else "") & Img(I));
   begin
      Clear (Paper);
      Rect (0.0,0.0,1920.0,86.0,Ink);
      Draw (Title,50.0,55.0,"Шкатулка Лавлейс",Paper);
      Draw (Meta,1050.0,51.0,"SU1190  /  27.11.2026",Light);
      Draw_Right (Code,1870.0,53.0,"11:" & Two(Minute) & ":" & Two(Sec) & " МСК",Paper);
      Draw (Title,50.0,132.0,"Москва → Казань",Ink);
      Draw_Right (Meta,994.0,128.0,"SVO   /   KZN",Ink);
      Map (T,R);
      V_Line (1020.0,86.0,765.0,Grid);
      Draw (Meta,1060.0,130.0,"ADA   /   AIR_MUSIC.ADB",Ink);
      Draw (Display,1055.0,230.0,Img(E.Meter) & "/4",Ink);
      Draw (Title,1280.0,206.0,Name,Ink);
      Draw (Small,1280.0,244.0,"Поворот за 8 с к началу такта: " &
            Img(Integer(E.Turn)) & "°",Ink);
      H_Line (1060.0,1868.0,282.0,Grid);
      Draw (Code,1060.0,338.0,"Turn := Signed_Turn (Now.Track - Previous.Track);",Ink);
      Draw (Code,1060.0,390.0,"Meter := Meter_For (Turn, Now.Feet - Previous.Feet);",Ink);
      Draw (Code,1060.0,442.0,"Strike (E, Pin.Note);", (if Energy(E)>0.0 then Red else Ink));
      H_Line (1060.0,1868.0,478.0,Grid);
      for I in 1 .. E.Meter loop
         declare
            X : constant Float := 1096.0 + Float(I-1)*90.0;
         begin
            Ring (X,560.0,28.0,1.0,Ink);
            if E.Beat=I then Disc (X,560.0,24.0,Red); end if;
            Draw (Code,X-6.0,567.0,Img(I),Ink);
         end;
      end loop;
      Draw (Title,1575.0,570.0,Grouping,Ink);
      Draw (Small,1060.0,651.0,"Полёт задаёт акценты такта.",Ink);
      Draw (Small,1060.0,693.0,"Цифры дроби Бернулли выбирают язычки.",Ink);
      Rect (0.0,766.0,1920.0,1080.0,Ink);
      for K in Bernoulli.Index loop
         if Natural(Score.Phrase_Of(K).Start)<=Step then N:=K; end if;
      end loop;
      Draw (Meta,50.0,816.0,"ШКАТУЛКА   /   КОЛЕБАНИЯ УДАРОВ",Light);
      Draw (Title,50.0,888.0,(if Energy(E)>0.0 then "Удар" else "Пауза"),Paper);
      if Step < Natural(Score.Coda_Start) then
         Draw (Small,50.0,950.0,"B" & Subscript(Natural(N)) & " = " &
               (if Bernoulli.Is_Negative(N) then "−" else "") &
               Bernoulli.Numerator_Digits(N) & "/" & Bernoulli.Denominator_Digits(N),Light);
      end if;
      H_Line (500.0,1870.0,930.0,Grid,0.5);
      for I in 0 .. 1368 loop
         declare
            Time : constant Float := Position - Float (1368-I)/155.0;
            K : constant Integer := Integer(Float'Floor(Time));
            Phase : constant Float := Time-Float(K);
            Y : Float;
         begin
            if K >= 0 then
               Y := 930.0 - 98.0 * Energy(At_Step(K)) * Exp(-4.3*Phase) * Sin(35.0*Phase);
               Disc (500.0+Float(I),Y,1.8,Red);
            end if;
         end;
      end loop;
      V_Line (1869.0,830.0,1030.0,Paper);
   end Draw;
end Box;
