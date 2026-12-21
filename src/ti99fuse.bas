' ti99fuse - Userspace FUSE Filesystem Driver for TI-99/4A Disk Images
' Copyright (C) 2026 ti99fuse development project
'
' AI Assistance Disclosure: Portions of this source code, including libfuse C
' ABI bindings, TI-99/4A filesystem parsing, and BASIC detokenization logic,
' were developed with significant assistance from AI tools.
'
' This program is free software: you can redistribute it and/or modify
' it under the terms of the GNU General Public License as published by
' the Free Software Foundation, either version 3 of the License, or
' (at your option) any later version.
'
' This program is distributed in the hope that it will be useful,
' but WITHOUT ANY WARRANTY; without even the implied warranty of
' MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
' GNU General Public License for more details.
'
' You should have received a copy of the GNU General Public License
' along with this program.  If not, see <https://gnu.org>.
' ==============================================================================

#inclib "fuse"

Type timespec
    tv_sec As LongInt
    tv_nsec As LongInt
End Type

Type stat_t
    st_dev As ULongInt
    st_ino As ULongInt
    st_nlink As ULongInt
    st_mode As ULong
    st_uid As ULong
    st_gid As ULong
    __pad0 As ULong
    st_rdev As ULongInt
    st_size As LongInt
    st_blksize As LongInt
    st_blocks As LongInt
    st_atim As timespec
    st_mtim As timespec
    st_ctim As timespec
    __glibc_reserved(0 To 2) As LongInt
End Type

#assert SizeOf(stat_t) = 144

Type fuse_fill_dir_t As Function CDecl (ByVal buf As Any Ptr, ByVal name As ZString Ptr, ByVal stbuf As stat_t Ptr, ByVal off As LongInt) As Long

Type fuse_operations
    getattr As Function CDecl (ByVal path As ZString Ptr, ByVal stbuf As stat_t Ptr) As Long
    readlink As Any Ptr
    getdir As Any Ptr
    mknod As Any Ptr
    mkdir As Any Ptr
    unlink As Any Ptr
    rmdir As Any Ptr
    symlink As Any Ptr
    rename As Any Ptr
    link As Any Ptr
    chmod As Any Ptr
    chown As Any Ptr
    truncate As Any Ptr
    utime As Any Ptr
    open As Function CDecl (ByVal path As ZString Ptr, ByVal fi As Any Ptr) As Long
    read As Function CDecl (ByVal path As ZString Ptr, ByVal buf As ZString Ptr, ByVal size As ULongInt, ByVal offset As LongInt, ByVal fi As Any Ptr) As Long
    write As Any Ptr
    statfs As Any Ptr
    flush As Any Ptr
    release As Any Ptr
    fsync As Any Ptr
    setxattr As Any Ptr
    getxattr As Any Ptr
    listxattr As Any Ptr
    removexattr As Any Ptr
    opendir As Any Ptr
    readdir As Function CDecl (ByVal path As ZString Ptr, ByVal buf As Any Ptr, ByVal filler As fuse_fill_dir_t, ByVal offset As LongInt, ByVal fi As Any Ptr) As Long
    releasedir As Any Ptr
    fsyncdir As Any Ptr
    init As Any Ptr
    destroy As Any Ptr
    access As Any Ptr
    create As Any Ptr
    ftruncate As Any Ptr
    fgetattr As Any Ptr
    lock As Any Ptr
    utimens As Any Ptr
    bmap As Any Ptr
End Type

Extern "C"
    Declare Function fuse_main_real CDecl Alias "fuse_main_real" ( _
        ByVal argc As Long, _
        ByVal argv As ZString Ptr Ptr, _
        ByVal op As fuse_operations Ptr, _
        ByVal op_size As ULongInt, _
        ByVal user_data As Any Ptr _
    ) As Long
End Extern

Type TIFileEntry
    filename As String
    fdr_sector As UShort
    status_flags As UByte
    records_per_sector As UByte
    total_sectors As UShort
    eof_offset As UByte
    record_len As UByte
    num_records As UShort
    byte_size As LongInt
    fdr_raw(0 To 255) As UByte
    is_decoded As Boolean
    decoded_text As String
End Type

Dim Shared dsk_filename As String
Dim Shared ti_files(0 To 126) As TIFileEntry
Dim Shared ti_file_count As Long
Dim Shared xb_tokens(128 To 255) As String
Dim Shared abasic_tokens(255) As String

Declare Sub InitXBTokens()
Declare Sub ReadSector(ByVal sec_num As UShort, ByVal buf As UByte Ptr)
Declare Function GetTIFileType(ByVal idx As Long) As String
Declare Sub LoadTIDirectory()
Declare Function FindTIFile(ByVal path As ZString Ptr) As Long
Declare Function GetPhysicalSector(ByVal idx As Long, ByVal logical_sec As UShort) As Long
Declare Function DetokenizeLine(raw() As UByte, ByVal start_pos As Long, ByVal max_pos As Long) As String
Declare Function TryDecodeXBProgram(ByVal idx As Long, ByVal is_iv254 As Boolean) As Boolean
Declare Sub DecodeDisVarFile(ByVal idx As Long)
Declare Sub DecodeDisFixFile(ByVal idx As Long)
Declare Sub BuildTIFILESHeader(ByVal idx As Long, ByVal hdr As UByte Ptr)

Sub InitXBTokens()
    abasic_tokens(&HB7) = "VALIDATE ("

    xb_tokens(&H81) = "ELSE"    : xb_tokens(&H82) = "::"      : xb_tokens(&H83) = "!"
    xb_tokens(&H84) = "IF"      : xb_tokens(&H85) = "GO"      : xb_tokens(&H86) = "GOTO"
    xb_tokens(&H87) = "GOSUB"   : xb_tokens(&H88) = "RETURN"  : xb_tokens(&H89) = "DEF"
    xb_tokens(&H8A) = "DIM"     : xb_tokens(&H8B) = "END"     : xb_tokens(&H8C) = "FOR"
    xb_tokens(&H8D) = "LET"     : xb_tokens(&H8E) = "BREAK"   : xb_tokens(&H8F) = "UNBREAK"
    xb_tokens(&H90) = "TRACE"   : xb_tokens(&H91) = "UNTRACE" : xb_tokens(&H92) = "INPUT"
    xb_tokens(&H93) = "DATA"    : xb_tokens(&H94) = "RESTORE" : xb_tokens(&H95) = "RANDOMIZE"
    xb_tokens(&H96) = "NEXT"    : xb_tokens(&H97) = "READ"    : xb_tokens(&H98) = "STOP"
    xb_tokens(&H99) = "DELETE"  : xb_tokens(&H9A) = "REM"     : xb_tokens(&H9B) = "ON"
    xb_tokens(&H9C) = "PRINT"   : xb_tokens(&H9D) = "CALL"    : xb_tokens(&H9E) = "OPTION"
    xb_tokens(&H9F) = "OPEN"    : xb_tokens(&HA0) = "CLOSE"   : xb_tokens(&HA1) = "SUB"
    xb_tokens(&HA2) = "DISPLAY" : xb_tokens(&HA3) = "IMAGE"   : xb_tokens(&HA4) = "ACCEPT"
    xb_tokens(&HA5) = "ERROR"   : xb_tokens(&HA6) = "WARNING" : xb_tokens(&HA7) = "SUBEXIT"
    xb_tokens(&HA8) = "SUBEND"  : xb_tokens(&HA9) = "RUN"     : xb_tokens(&HAA) = "LINPUT"
    xb_tokens(&HB0) = "THEN"    : xb_tokens(&HB1) = "TO"      : xb_tokens(&HB2) = "STEP"
    xb_tokens(&HB3) = ","       : xb_tokens(&HB4) = ";"       : xb_tokens(&HB5) = ":"
    xb_tokens(&HB6) = ")"       : xb_tokens(&HB7) = "("       : xb_tokens(&HB8) = "&"
    xb_tokens(&HBA) = "OR"      : xb_tokens(&HBB) = "AND"     : xb_tokens(&HBC) = "XOR"
    xb_tokens(&HBD) = "NOT"     : xb_tokens(&HBE) = "="       : xb_tokens(&HBF) = "<"
    xb_tokens(&HC0) = ">"       : xb_tokens(&HC1) = "+"       : xb_tokens(&HC2) = "-"
    xb_tokens(&HC3) = "*"       : xb_tokens(&HC4) = "/"       : xb_tokens(&HC5) = "^"
    xb_tokens(&HC9) = "LINE"    : xb_tokens(&HCA) = "OFF"     : xb_tokens(&HCB) = "ABS"
    xb_tokens(&HCC) = "ATN"     : xb_tokens(&HCD) = "COS"     : xb_tokens(&HCE) = "EXP"
    xb_tokens(&HCF) = "INT"     : xb_tokens(&HD0) = "LOG"     : xb_tokens(&HD1) = "SGN"
    xb_tokens(&HD2) = "SIN"     : xb_tokens(&HD3) = "SQR"     : xb_tokens(&HD4) = "TAN"
    xb_tokens(&HD5) = "LEN"     : xb_tokens(&HD6) = "CHR$"    : xb_tokens(&HD7) = "RND"
    xb_tokens(&HD8) = "SEG$"    : xb_tokens(&HD9) = "POS"     : xb_tokens(&HDA) = "VAL"
    xb_tokens(&HDB) = "STR$"    : xb_tokens(&HDC) = "ASC"     : xb_tokens(&HDD) = "PI"
    xb_tokens(&HDE) = "REC"     : xb_tokens(&HDF) = "MAX"     : xb_tokens(&HE0) = "MIN"
    xb_tokens(&HE1) = "RPT$"    : xb_tokens(&HE8) = "NUMERIC" : xb_tokens(&HE9) = "DIGIT"
    xb_tokens(&HEA) = "UALPHA"  : xb_tokens(&HEB) = "SIZE"    : xb_tokens(&HEC) = "ALL"
    xb_tokens(&HED) = "USING"   : xb_tokens(&HEE) = "BEEP"    : xb_tokens(&HEF) = "ERASE"
    xb_tokens(&HF0) = "AT"      : xb_tokens(&HF1) = "BASE"    : xb_tokens(&HF2) = "VARIABLE"
    xb_tokens(&HF3) = "RELATIVE": xb_tokens(&HF4) = "INTERNAL": xb_tokens(&HF5) = "SEQUENTIAL"
    xb_tokens(&HF6) = "OUTPUT"  : xb_tokens(&HF7) = "UPDATE"  : xb_tokens(&HF8) = "APPEND"
    xb_tokens(&HF9) = "FIXED"   : xb_tokens(&HFA) = "PERMANENT": xb_tokens(&HFB) = "TAB"
    xb_tokens(&HFC) = "#"       : xb_tokens(&HFD) = "VALIDATE"
End Sub

Sub ReadSector(ByVal sec_num As UShort, ByVal buf As UByte Ptr)
    Dim f As Long = FreeFile
    If Open(dsk_filename For Binary Access Read As #f) = 0 Then
        Get #f, (CLngInt(sec_num) * 256) + 1, *buf, 256
        Close #f
    End If
End Sub

Function GetPhysicalSector(ByVal idx As Long, ByVal logical_sec As UShort) As Long
    Dim prev_end As UShort = 0
    For c As Long = 0 To 75
        Dim off As Long = &H1C + (c * 3)
        Dim b0 As UByte = ti_files(idx).fdr_raw(off)
        Dim b1 As UByte = ti_files(idx).fdr_raw(off + 1)
        Dim b2 As UByte = ti_files(idx).fdr_raw(off + 2)
        If b0 = 0 And b1 = 0 And b2 = 0 Then Exit For
        
        Dim start_sec As UShort = CUShort(b0) Or (CUShort(b1 And &H0F) Shl 8)
        Dim end_off As UShort = (CUShort(b1) Shr 4) Or (CUShort(b2) Shl 4)
        
        If logical_sec <= end_off Then
            Return start_sec + (logical_sec - prev_end)
        End If
        prev_end = end_off + 1
    Next
    Return -1
End Function

Function DetokenizeLine(raw() As UByte, ByVal start_pos As Long, ByVal max_pos As Long) As String
    Dim res As String = ""
    Dim p As Long = start_pos
    While p < max_pos
        Dim b As UByte = raw(p)
        p += 1
        If b = 0 Then Exit While
        
        If b = &HC7 Then ' Quoted string
            If p >= max_pos Then Exit While
            Dim slen As UByte = raw(p): p += 1
            res &= Chr(34)
            For k As Long = 1 To slen
                If p < max_pos Then res &= Chr(raw(p)): p += 1
            Next
            res &= Chr(34)
        ElseIf b = &HC8 Then ' Unquoted string / number
            If p >= max_pos Then Exit While
            Dim slen As UByte = raw(p): p += 1
            For k As Long = 1 To slen
                If p < max_pos Then res &= Chr(raw(p)): p += 1
            Next
                ElseIf b = &HC9 Then ' Line number reference (after THEN/ELSE/GOTO/GOSUB)
            If p + 1 < max_pos Then
                Dim target_ln As UShort = (CUShort(raw(p)) Shl 8) Or raw(p + 1)
                p += 2
                res &= Str(target_ln)
            End If
        ElseIf b = &HFE Then ' Myarc ABASIC extended token prefix
            If p < max_pos Then
                Dim ext_op As UByte = raw(p): p += 1
                res &= " [ABASIC_" & Hex(ext_op, 2) & "] "
            End If
        ElseIf b >= &H80 Then
            Dim kw As String = xb_tokens(b)
            If kw <> "" Then
                If Len(kw) > 1 And Left(kw, 1) >= "A" And Left(kw, 1) <= "Z" Then
                    If Right(res, 1) <> " " And Right(res, 1) <> ":" And Right(res, 1) <> "(" And res <> "" Then res &= " "
                    res &= kw & " "
                Else
                    res &= kw
                End If
            End If
        Else
            res &= Chr(b)
        End If
    Wend
    Return RTrim(res)
End Function

Function TryDecodeXBProgram(ByVal idx As Long, ByVal is_iv254 As Boolean) As Boolean
    Dim raw() As UByte
    Dim raw_len As Long = 0
    Dim sec_data(0 To 255) As UByte
    Dim start_lnt As UShort = 0
    Dim end_lnt As UShort = 0
    Dim tok_base As Long = 0

    With ti_files(idx)
        If .total_sectors = 0 Then Return False
        ReDim raw(0 To (CLng(.total_sectors) * 256) - 1)

    	If is_iv254 Then
            Dim rec_idx As Long = 0
            Dim has_abcd As Boolean = False
            Dim max_rlen As Long = IIf(.record_len > 0, .record_len, 254)

            For log_sec As UShort = 0 To .total_sectors - 1
                Dim phys_sec As Long = GetPhysicalSector(idx, log_sec)
                If phys_sec < 0 Then Exit For
                ReadSector(phys_sec, @sec_data(0))

                If (sec_data(0) = &HFF) Or (sec_data(0) > max_rlen) Then Exit For

                Dim pos_in_sec As Long = 0
                While pos_in_sec < 256
                    Dim rlen As UByte = sec_data(pos_in_sec)
                    ' &HFF marks end of THIS sector -> advance to next sector
                    If rlen = &HFF Then Exit While
                    ' Any record length exceeding max_rlen is unused sector padding at EOF -> stop file
                    If rlen > max_rlen Then Exit For

                    pos_in_sec += 1
                    If pos_in_sec + rlen > 256 Then Exit While

                    If rec_idx = 0 And rlen >= 8 And sec_data(pos_in_sec) = &HAB And sec_data(pos_in_sec + 1) = &HCD Then
                        has_abcd = True
                        end_lnt = (CUShort(sec_data(pos_in_sec + 2)) Shl 8) Or sec_data(pos_in_sec + 3)
                        start_lnt = (CUShort(sec_data(pos_in_sec + 4)) Shl 8) Or sec_data(pos_in_sec + 5)
                    Else
                        For k As Long = 0 To rlen - 1
                            raw(raw_len) = sec_data(pos_in_sec + k)
                            raw_len += 1
                        Next
                    End If

                    rec_idx += 1
                    pos_in_sec += rlen
                Wend
            Next

            If Not has_abcd Or raw_len < 8 Then Return False
            If end_lnt < start_lnt Then Swap start_lnt, end_lnt
            Dim lnt_bytes As Long = CLng(end_lnt - start_lnt) + 1
            If lnt_bytes < 4 Or (lnt_bytes Mod 4) <> 0 Or lnt_bytes >= raw_len Then Return False
            tok_base = lnt_bytes
        Else
            For log_sec As UShort = 0 To .total_sectors - 1
                Dim phys_sec As Long = GetPhysicalSector(idx, log_sec)
                If phys_sec < 0 Then Exit For
                ReadSector(phys_sec, @sec_data(0))
                Dim lim As Long = 256
                If (log_sec = .total_sectors - 1) And (.eof_offset > 0) Then lim = .eof_offset
                For k As Long = 0 To lim - 1
                    raw(raw_len) = sec_data(k)
                    raw_len += 1
                Next
            Next

            If raw_len < 12 Then Return False
            end_lnt = (CUShort(raw(2)) Shl 8) Or raw(3)
            start_lnt = (CUShort(raw(4)) Shl 8) Or raw(5)
            If end_lnt < start_lnt Then Swap start_lnt, end_lnt
            Dim lnt_bytes As Long = CLng(end_lnt - start_lnt) + 1
            If lnt_bytes < 4 Or (lnt_bytes Mod 4) <> 0 Or (8 + lnt_bytes) >= raw_len Then Return False
            tok_base = 8 + lnt_bytes
        End If

        Dim lnt_offset As Long = IIf(is_iv254, 0, 8)
        Dim num_lines As Long = (CLng(end_lnt - start_lnt) + 1) \ 4
        Dim out_txt As String = ""

        For i As Long = num_lines - 1 To 0 Step -1
            Dim entry_off As Long = lnt_offset + (i * 4)
            Dim line_num As UShort = (CUShort(raw(entry_off)) Shl 8) Or raw(entry_off + 1)
            Dim line_ptr As UShort = (CUShort(raw(entry_off + 2)) Shl 8) Or raw(entry_off + 3)
            If line_num = 0 Then Return False

            Dim rel_off As Long = CLng(line_ptr) - CLng(end_lnt + 1)
            Dim tok_pos As Long = tok_base + rel_off
            If tok_pos < tok_base Or tok_pos >= raw_len Then Return False

            Dim line_len As UByte = raw(tok_pos - 1)
            If tok_pos + line_len > raw_len Then line_len = raw_len - tok_pos

            out_txt &= Str(line_num) & " " & DetokenizeLine(raw(), tok_pos, tok_pos + line_len) & Chr(10)
        Next

        .decoded_text = out_txt
        Return True
    End With
End Function

Sub DecodeDisVarFile(ByVal idx As Long)
    Dim out_txt As String = ""
    Dim sec_data(0 To 255) As UByte
    
    With ti_files(idx)
        Dim max_rlen As Long = IIf(.record_len > 0, .record_len, 254)
        
        For log_sec As UShort = 0 To .total_sectors - 1
            Dim phys_sec As Long = GetPhysicalSector(idx, log_sec)
            If phys_sec < 0 Then Exit For
            ReadSector(phys_sec, @sec_data(0))
            
            If (sec_data(0) = &HFF) Or (sec_data(0) > max_rlen) Then Exit For
            
            Dim pos_in_sec As Long = 0
            While pos_in_sec < 256
                Dim rec_len As UByte = sec_data(pos_in_sec)
                
                ' &HFF marks end of THIS sector -> advance to next sector
                If rec_len = &HFF Then Exit While
                
                ' Any length > max_rlen is unused padding at EOF -> stop file
                If rec_len > max_rlen Then Exit For
                
                pos_in_sec += 1
                If pos_in_sec + rec_len > 256 Then Exit While
                
                Dim line_str As String = Space(rec_len)
                Dim has_ascii As Boolean = (rec_len = 0)
                For c As Long = 0 To rec_len - 1
                    Dim ch As UByte = sec_data(pos_in_sec + c)
                    If (ch >= &H20) And (ch <= &H7E) Then has_ascii = True
                    line_str[c] = ch
                Next
                
                ' A non-empty DISPLAY record with zero printable ASCII chars is MFM/sector fill at EOF
                If Not has_ascii Then
                    .decoded_text = out_txt
                    Exit Sub
                End If
                
                out_txt &= line_str & Chr(10)
                pos_in_sec += rec_len
            Wend
        Next
        .decoded_text = out_txt
    End With
End Sub

Sub DecodeDisFixFile(ByVal idx As Long)
    Dim out_txt As String = ""
    Dim sec_data(0 To 255) As UByte
    Dim rec_count As UShort = 0
    
    With ti_files(idx)
        Dim rlen As Long = .record_len
        If rlen = 0 Then rlen = 80
        Dim rps As Long = .records_per_sector
        If rps = 0 Then rps = 256 \ rlen
        
        For log_sec As UShort = 0 To .total_sectors - 1
            Dim phys_sec As Long = GetPhysicalSector(idx, log_sec)
            If phys_sec < 0 Then Exit For
            ReadSector(phys_sec, @sec_data(0))
            
            For r As Long = 0 To rps - 1
                If (.num_records > 0) And (rec_count >= .num_records) Then Exit For
                Dim pos_in_sec As Long = r * rlen
                If pos_in_sec + rlen > 256 Then Exit For
                
                Dim line_str As String = Space(rlen)
                For c As Long = 0 To rlen - 1
                    line_str[c] = sec_data(pos_in_sec + c)
                Next
                out_txt &= RTrim(line_str) & Chr(10)
                rec_count += 1
            Next
        Next
        .decoded_text = out_txt
    End With
End Sub


Sub BuildTIFILESHeader(ByVal idx As Long, ByVal hdr As UByte Ptr)
    For i As Long = 0 To 127
        hdr[i] = 0
    Next
    hdr[0] = &H07
    hdr[1] = Asc("T"): hdr[2] = Asc("I"): hdr[3] = Asc("F")
    hdr[4] = Asc("I"): hdr[5] = Asc("L"): hdr[6] = Asc("E"): hdr[7] = Asc("S")
    With ti_files(idx)
        hdr[8] = (.total_sectors Shr 8) And &HFF
        hdr[9] = .total_sectors And &HFF
        hdr[10] = .status_flags
        hdr[11] = .records_per_sector
        hdr[12] = .eof_offset
        hdr[13] = .record_len
        hdr[14] = .num_records And &HFF
        hdr[15] = (.num_records Shr 8) And &HFF
        For c As Long = 0 To 9
            hdr[16 + c] = .fdr_raw(c)
        Next
    End With
End Sub

Function GetTIFileType(ByVal idx As Long) As String
    Dim desc As String = ""
    With ti_files(idx)
        If (.status_flags And &H01) = &H01 Then
            desc = "PROGRAM"
        Else
            If (.status_flags And &H02) = &H02 Then
                desc = "INT/"
            Else
                desc = "DIS/"
            End If

            If (.status_flags And &H80) = &H80 Then
                desc &= "VAR " & Str(.record_len)
            Else
                desc &= "FIX " & Str(.record_len)
            End If
        End If

        If (.status_flags And &H08) = &H08 Then
            desc &= " [PROT]"
        End If
    End With
    Return desc
End Function

Sub LoadTIDirectory()
    Dim sec0(0 To 255) As UByte
    Dim sec1(0 To 255) As UByte
    ReadSector(0, @sec0(0))
    ReadSector(1, @sec1(0))
    
    ti_file_count = 0
    For i As Long = 0 To 126
        Dim ptr_sec As UShort = (CUShort(sec1(i * 2)) Shl 8) Or sec1(i * 2 + 1)
        If ptr_sec = 0 Then Exit For
        
        With ti_files(ti_file_count)
            .fdr_sector = ptr_sec
            ReadSector(ptr_sec, @.fdr_raw(0))
            
            Dim raw_name As String = Space(10)
            For c As Long = 0 To 9
                raw_name[c] = .fdr_raw(c)
            Next
            .filename = RTrim(raw_name)
            
            .status_flags = .fdr_raw(&H0C)
            .records_per_sector = .fdr_raw(&H0D)
            .total_sectors = (CUShort(.fdr_raw(&H0E)) Shl 8) Or .fdr_raw(&H0F)
            .eof_offset = .fdr_raw(&H10)
            .record_len = .fdr_raw(&H11)
            .num_records = (CUShort(.fdr_raw(&H13)) Shl 8) Or .fdr_raw(&H12)
            
            If .total_sectors = 0 Then
                .byte_size = 0
            ElseIf .eof_offset = 0 Then
                .byte_size = CLngInt(.total_sectors) * 256
            Else
                .byte_size = (CLngInt(.total_sectors - 1) * 256) + .eof_offset
            End If

            .is_decoded = False
            If (.status_flags And &H01) = &H01 Then
                ' Try XB/ABASIC detokenizer; fall back to TIFILES if machine code
                .is_decoded = TryDecodeXBProgram(ti_file_count, False)
            ElseIf ((.status_flags And &H82) = &H82) And (.record_len = 254) Then
                ' Large XB/ABASIC program saved as INT/VAR 254
                .is_decoded = TryDecodeXBProgram(ti_file_count, True)
            ElseIf (.status_flags And &H02) = 0 Then
                ' Only decode DISPLAY (ASCII) files as text; keep INTERNAL binary as TIFILES
                .is_decoded = True
                If (.status_flags And &H80) = &H80 Then
                    DecodeDisVarFile(ti_file_count)
                Else
                    DecodeDisFixFile(ti_file_count)
                End If
            End If

            Print Using "\          \  &   \               \  Sec: ###  Decoded: &"; _
                .filename; Hex(.status_flags, 2); GetTIFileType(ti_file_count); _
                .total_sectors; IIf(.is_decoded, "YES (Text/BAS)", "NO  (TIFILES)")
        End With
        ti_file_count += 1
    Next
    Print "Loaded " & ti_file_count & " files from " & dsk_filename
End Sub

Function FindTIFile(ByVal path As ZString Ptr) As Long
    Dim sPath As String = *path
    If Left(sPath, 1) = "/" Then sPath = Mid(sPath, 2)
    For i As Long = 0 To ti_file_count - 1
        If ti_files(i).filename = sPath Then Return i
    Next
    Return -1
End Function

Function ti_getattr CDecl (ByVal path As ZString Ptr, ByVal stbuf As stat_t Ptr) As Long
    Dim p As UByte Ptr = Cast(UByte Ptr, stbuf)
    For i As Long = 0 To SizeOf(stat_t) - 1
        p[i] = 0
    Next
    If *path = "/" Then
        stbuf->st_mode = &o040755
        stbuf->st_nlink = 2
        Return 0
    End If
    Dim idx As Long = FindTIFile(path)
    If idx >= 0 Then
        stbuf->st_mode = &o100444
        stbuf->st_nlink = 1
        If ti_files(idx).is_decoded Then
            stbuf->st_size = Len(ti_files(idx).decoded_text)
        Else
            stbuf->st_size = 128 + (CLngInt(ti_files(idx).total_sectors) * 256)
        End If
        Return 0
    End If
    Return -2
End Function

Function ti_readdir CDecl (ByVal path As ZString Ptr, ByVal buf As Any Ptr, ByVal filler As fuse_fill_dir_t, ByVal offset As LongInt, ByVal fi As Any Ptr) As Long
    If *path <> "/" Then Return -2
    filler(buf, @".", 0, 0)
    filler(buf, @"..", 0, 0)
    For i As Long = 0 To ti_file_count - 1
        filler(buf, StrPtr(ti_files(i).filename), 0, 0)
    Next
    Return 0
End Function

Function ti_open CDecl (ByVal path As ZString Ptr, ByVal fi As Any Ptr) As Long
    If FindTIFile(path) < 0 Then Return -2
    Return 0
End Function

Function ti_read CDecl (ByVal path As ZString Ptr, ByVal buf As ZString Ptr, ByVal size As ULongInt, ByVal offset As LongInt, ByVal fi As Any Ptr) As Long
    Dim idx As Long = FindTIFile(path)
    If idx < 0 Then Return -2
    Dim out_ptr As UByte Ptr = Cast(UByte Ptr, buf)

    If ti_files(idx).is_decoded Then
        Dim tlen As LongInt = Len(ti_files(idx).decoded_text)
        If offset >= tlen Then Return 0
        If offset + size > tlen Then size = tlen - offset
        Dim src_ptr As UByte Ptr = StrPtr(ti_files(idx).decoded_text)
        For b As Long = 0 To size - 1
            out_ptr[b] = src_ptr[offset + b]
        Next
        Return size
    End If

    Dim fsize As LongInt = 128 + (CLngInt(ti_files(idx).total_sectors) * 256)
    If offset >= fsize Then Return 0
    If offset + size > fsize Then size = fsize - offset
    Dim bytes_read As Long = 0

    If offset < 128 Then
        Dim hdr(0 To 127) As UByte
        BuildTIFILESHeader(idx, @hdr(0))
        Dim hdr_chunk As Long = 128 - offset
        If hdr_chunk > size Then hdr_chunk = size
        For b As Long = 0 To hdr_chunk - 1
            out_ptr[b] = hdr(offset + b)
        Next
        bytes_read += hdr_chunk
    End If

    Dim sec_data(0 To 255) As UByte
    While bytes_read < size
        Dim data_pos As LongInt = (offset + bytes_read) - 128
        Dim log_sec As UShort = data_pos \ 256
        Dim sec_off As Long = data_pos Mod 256
        Dim phys_sec As Long = GetPhysicalSector(idx, log_sec)
        If phys_sec < 0 Then Exit While
        ReadSector(phys_sec, @sec_data(0))
        Dim chunk As Long = 256 - sec_off
        If chunk > (size - bytes_read) Then chunk = size - bytes_read
        For b As Long = 0 To chunk - 1
            out_ptr[bytes_read + b] = sec_data(sec_off + b)
        Next
        bytes_read += chunk
    Wend
    Return bytes_read
End Function

dsk_filename = Command(1)
Dim mount_point As String = Command(2)
If dsk_filename = "" Or mount_point = "" Then
    Print "Usage: ti99fuse <image.dsk> <mount_point>"
    End 1
End If

InitXBTokens()
LoadTIDirectory()

Dim ops As fuse_operations
ops.getattr = @ti_getattr
ops.readdir = @ti_readdir
ops.open = @ti_open
ops.read = @ti_read

Dim args(0 To 3) As ZString Ptr
args(0) = @"ti99fuse"
args(1) = @"-f"
args(2) = @"-s"
args(3) = StrPtr(mount_point)

Print "Mounting " & dsk_filename & " at " & mount_point & "..."
fuse_main_real(4, @args(0), @ops, SizeOf(fuse_operations), 0)

