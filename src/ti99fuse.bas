' ti99fuse - Userspace FUSE Filesystem Driver for TI-99/4A & Geneve 9640 Images
' Copyright (C) 2026 ti99fuse development project
'
' AI Assistance Disclosure: Portions of this source code, including libfuse C
' ABI bindings, TI-99/4A & Geneve 9640 filesystem parsing, and BASIC detokenization
' logic, were developed with significant assistance from AI tools.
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

Type group_t
    gr_name As ZString Ptr
    gr_passwd As ZString Ptr
    gr_gid As ULong
    gr_mem As ZString Ptr Ptr
End Type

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

    Declare Function getgrnam CDecl Alias "getgrnam" (ByVal name As ZString Ptr) As group_t Ptr
    Declare Function getuid CDecl Alias "getuid" () As ULong
    Declare Function getgid CDecl Alias "getgid" () As ULong
End Extern

' 994xx GID constants for TI-99/4A & Geneve 9640 file types
Const GID_994_DIR   As ULong = 99400
Const GID_994_PROG  As ULong = 99401
Const GID_994_DF80  As ULong = 99402
Const GID_994_DF128 As ULong = 99403
Const GID_994_DFIX  As ULong = 99404
Const GID_994_DV80  As ULong = 99405
Const GID_994_DV254 As ULong = 99406
Const GID_994_DVAR  As ULong = 99407
Const GID_994_IF128 As ULong = 99408
Const GID_994_IFIX  As ULong = 99409
Const GID_994_IV254 As ULong = 99410
Const GID_994_IVAR  As ULong = 99411

Type TIFileEntry
    filename As String
    parent_dir As Long
    fdr_sector As ULong
    status_flags As UByte
    records_per_sector As UByte
    total_sectors As ULong
    eof_offset As UByte
    record_len As UByte
    num_records As ULong
    byte_size As LongInt
    file_gid As ULong
    fdr_raw(0 To 255) As UByte
    is_decoded As Boolean
    decoded_text As String
End Type

Type TIDirEntry
    dirname As String
    parent_dir As Long
    ddr_au As UShort
    fdir_sector As ULong
End Type

Dim Shared dsk_filename As String
Dim Shared is_pc99_track As Boolean
Dim Shared sector_offsets() As LongInt
Dim Shared total_disk_sectors As ULong

Dim Shared is_hard_disk As Boolean
Dim Shared sectors_per_au As ULong
Dim Shared floppy_au_sectors As ULong

Dim Shared mount_uid As ULong
Dim Shared default_gid As ULong
Dim Shared gid_994dir As ULong

Dim Shared ti_dirs() As TIDirEntry
Dim Shared ti_dir_count As Long
Dim Shared ti_files() As TIFileEntry
Dim Shared ti_file_count As Long

Dim Shared xb_tokens(128 To 255) As String
Dim Shared abasic_tokens(255) As String

Declare Sub InitXBTokens()
Declare Function CanUseAllowOther() As Boolean
Declare Function Resolve994Group(ByVal grp_name As String, ByVal fallback_gid As ULong) As ULong
Declare Function GetTIFileGID(ByVal flags As UByte, ByVal rlen As UByte) As ULong
Declare Function BuildDiskSectorMap() As Boolean
Declare Sub ReadSector(ByVal sec_num As ULong, ByVal buf As UByte Ptr)
Declare Function AddTIDir(ByVal dname As String, ByVal parent As Long, ByVal ddr_au As UShort, ByVal fdir_sec As ULong) As Long
Declare Sub LoadFilesFromFDIR(ByVal dir_idx As Long, ByVal fdir_sec As ULong)
Declare Sub ParseHDDirectoryTree(ByVal dir_idx As Long, ByVal ddr_sec As ULong, ByVal depth As Long)
Declare Sub LoadTIDirectory()
Declare Function FindTIDir(ByVal path As String) As Long
Declare Function FindTIFile(ByVal path As String) As Long
Declare Function GetTIFileType(ByVal idx As Long) As String
Declare Function DetokenizeLine(raw() As UByte, ByVal start_pos As Long, ByVal end_pos As Long) As String
Declare Function GetPhysicalSector(ByVal idx As Long, ByVal logical_sec As ULong) As Long
Declare Function TryDecodeXBProgram(ByVal idx As Long, ByVal is_iv254 As Boolean) As Boolean
Declare Sub DecodeDisVarFile(ByVal idx As Long)
Declare Sub DecodeDisFixFile(ByVal idx As Long)
Declare Sub BuildTIFILESHeader(ByVal idx As Long, ByVal hdr As UByte Ptr)

Function CanUseAllowOther() As Boolean
    If getuid() = 0 Then Return True
    Dim f As Long = FreeFile
    If Open("/etc/fuse.conf" For Input As #f) <> 0 Then Return False
    Dim ln As String
    While Not Eof(f)
        Line Input #f, ln
        ln = Trim(ln)
        If Left(ln, 1) = "#" Then Continue While
        If InStr(ln, "user_allow_other") > 0 Then
            Close #f
            Return True
        End If
    Wend
    Close #f
    Return False
End Function

Function Resolve994Group(ByVal grp_name As String, ByVal fallback_gid As ULong) As ULong
    Dim g As group_t Ptr = getgrnam(StrPtr(grp_name))
    If g <> 0 Then Return g->gr_gid
    Return fallback_gid
End Function

Function GetTIFileGID(ByVal flags As UByte, ByVal rlen As UByte) As ULong
    If (flags And &H01) = &H01 Then
        Return Resolve994Group("994prog", GID_994_PROG)
    End If

    Dim is_internal As Boolean = ((flags And &H02) = &H02)
    Dim is_variable As Boolean = ((flags And &H80) = &H80)

    If is_internal Then
        If is_variable Then
            If rlen = 254 Then Return Resolve994Group("994iv254", GID_994_IV254)
            Return Resolve994Group("994ivar", GID_994_IVAR)
        Else
            If rlen = 128 Then Return Resolve994Group("994if128", GID_994_IF128)
            Return Resolve994Group("994ifix", GID_994_IFIX)
        End If
    Else
        If is_variable Then
            If rlen = 80 Then Return Resolve994Group("994dv80", GID_994_DV80)
            If rlen = 254 Then Return Resolve994Group("994dv254", GID_994_DV254)
            Return Resolve994Group("994dvar", GID_994_DVAR)
        Else
            If rlen = 80 Then Return Resolve994Group("994df80", GID_994_DF80)
            If rlen = 128 Then Return Resolve994Group("994df128", GID_994_DF128)
            Return Resolve994Group("994dfix", GID_994_DFIX)
        End If
    End If
End Function

Function BuildDiskSectorMap() As Boolean
    is_pc99_track = False
    total_disk_sectors = 0

    Dim f As Long = FreeFile
    If Open(dsk_filename For Binary Access Read As #f) <> 0 Then Return False
    Dim fsize As LongInt = Lof(f)

    ' Check for PC99 FM/MFM track-dump floppy images
    Dim track_len As Long = 0
    If (fsize = 130120) Or (fsize = 260240) Then
        track_len = 3253
    ElseIf (fsize = 274880) Or (fsize = 549760) Or (fsize = 1099520) Then
        track_len = 6872
    End If

    ' Raw sector dump (.dsk, .hd, .img, SCSI/HFDC/IDE images up to 248 MiB)
    If track_len = 0 Then
        total_disk_sectors = fsize \ 256
        Close #f
        Return (total_disk_sectors > 0)
    End If

    is_pc99_track = True
    ReDim sector_offsets(0 To 16383)
    For i As Long = 0 To 16383
        sector_offsets(i) = -1
    Next

    Dim num_tracks As Long = fsize \ track_len
    Dim trk_buf() As UByte
    ReDim trk_buf(0 To track_len - 1)

    Dim spt As Long = 9
    Dim sides As Long = IIf(num_tracks > 40, 2, 1)
    Dim tracks_per_side As Long = IIf(sides = 2, num_tracks \ 2, num_tracks)

    For t_idx As Long = 0 To num_tracks - 1
        Dim base_off As LongInt = CLngInt(t_idx) * track_len
        Get #f, base_off + 1, trk_buf(0), track_len

        Dim p As Long = 0
        While p < track_len - 270
            If trk_buf(p) = &HFE And trk_buf(p + 4) = &H01 And trk_buf(p + 5) = &HF7 And trk_buf(p + 6) = &HF7 Then
                Dim id_trk As Long = trk_buf(p + 1)
                Dim id_side As Long = trk_buf(p + 2)
                Dim id_sec As Long = trk_buf(p + 3)

                For d As Long = p + 7 To p + 70
                    If d + 256 < track_len Then
                        If trk_buf(d) = &HFB Or trk_buf(d) = &HF8 Then
                            Dim data_off As LongInt = base_off + d + 1
                            If id_trk = 0 And id_side = 0 And id_sec = 0 Then
                                If trk_buf(d + 1 + &H0C) > 0 Then spt = trk_buf(d + 1 + &H0C)
                                If trk_buf(d + 1 + &H12) > 0 Then sides = trk_buf(d + 1 + &H12)
                                If trk_buf(d + 1 + &H11) > 0 Then tracks_per_side = trk_buf(d + 1 + &H11)
                            End If

                            Dim lsec As Long = -1
                            If id_side = 0 Then
                                lsec = (id_trk * spt) + id_sec
                            Else
                                lsec = ((tracks_per_side + (tracks_per_side - 1 - id_trk)) * spt) + id_sec
                            End If

                            If lsec >= 0 And lsec <= UBound(sector_offsets) Then
                                sector_offsets(lsec) = data_off
                                If lsec + 1 > total_disk_sectors Then total_disk_sectors = lsec + 1
                            End If
                            p = d + 256
                            Exit For
                        End If
                    End If
                Next
            End If
            p += 1
        Wend
    Next

    Close #f
    Print "Detected PC99 track image (" & num_tracks & " tracks, " & spt & " sec/trk, " & sides & " sides)"
    Return (total_disk_sectors > 0)
End Function

Sub ReadSector(ByVal sec_num As ULong, ByVal buf As UByte Ptr)
    For i As Long = 0 To 255
        buf[i] = 0
    Next
    If sec_num >= total_disk_sectors Then Exit Sub

    Dim off As LongInt = -1
    If is_pc99_track Then
        If sec_num <= UBound(sector_offsets) Then off = sector_offsets(sec_num)
    Else
        off = CLngInt(sec_num) * 256
    End If
    If off < 0 Then Exit Sub

    Dim f As Long = FreeFile
    If Open(dsk_filename For Binary Access Read As #f) = 0 Then
        Get #f, off + 1, *buf, 256
        Close #f
    End If
End Sub

Sub InitXBTokens()
    For i As Long = 128 To 255
        xb_tokens(i) = ""
    Next
    For i As Long = 0 To 255
        abasic_tokens(i) = ""
    Next

    ' Standard TI BASIC & TI Extended BASIC Single-Byte Tokens (&H81..&HFC)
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

    ' Relational, Delimiters, and Operators (&HB0..&HC6)
    xb_tokens(&HB0) = "THEN"    : xb_tokens(&HB1) = "TO"      : xb_tokens(&HB2) = "STEP"
    xb_tokens(&HB3) = ","       : xb_tokens(&HB4) = ";"       : xb_tokens(&HB5) = ":"
    xb_tokens(&HB6) = ")"       : xb_tokens(&HB7) = "("       : xb_tokens(&HB8) = "&"
    xb_tokens(&HB9) = "#"
    xb_tokens(&HBA) = "OR"      : xb_tokens(&HBB) = "AND"     : xb_tokens(&HBC) = "XOR"
    xb_tokens(&HBD) = "NOT"     : xb_tokens(&HBE) = "="       : xb_tokens(&HBF) = "<"
    xb_tokens(&HC0) = ">"       : xb_tokens(&HC1) = "+"       : xb_tokens(&HC2) = "-"
    xb_tokens(&HC3) = "*"       : xb_tokens(&HC4) = "/"       : xb_tokens(&HC5) = "^"

    ' Intrinsic Functions & Sub-Keywords (&HCA..&HFC; note &HC7=str, &HC8=num, &HC9=line#)
    xb_tokens(&HCA) = "OFF"     : xb_tokens(&HCB) = "ABS"
    xb_tokens(&HCC) = "ATN"     : xb_tokens(&HCD) = "COS"     : xb_tokens(&HCE) = "EXP"
    xb_tokens(&HCF) = "INT"     : xb_tokens(&HD0) = "LOG"     : xb_tokens(&HD1) = "SGN"
    xb_tokens(&HD2) = "SIN"     : xb_tokens(&HD3) = "SQR"     : xb_tokens(&HD4) = "TAN"
    xb_tokens(&HD5) = "LEN"     : xb_tokens(&HD6) = "CHR$"    : xb_tokens(&HD7) = "RND"
    xb_tokens(&HD8) = "SEG$"    : xb_tokens(&HD9) = "POS"     : xb_tokens(&HDA) = "VAL"
    xb_tokens(&HDB) = "STR$"    : xb_tokens(&HDC) = "ASC"     : xb_tokens(&HDD) = "PI"
    xb_tokens(&HDE) = "REC"     : xb_tokens(&HDF) = "MAX"     : xb_tokens(&HE0) = "MIN"
    xb_tokens(&HE1) = "RPT$"    : xb_tokens(&HE2) = "WHILE"   : xb_tokens(&HE3) = "WEND"
    xb_tokens(&HAB) = "MERGE"
    xb_tokens(&HE4) = "REPEAT"  : xb_tokens(&HE5) = "UNTIL"
    xb_tokens(&HE6) = "VALIDATE": xb_tokens(&HE7) = "OTHERWISE"
    xb_tokens(&HE8) = "NUMERIC" : xb_tokens(&HE9) = "DIGIT"   : xb_tokens(&HEA) = "UALPHA"
    xb_tokens(&HEB) = "SIZE"    : xb_tokens(&HEC) = "ALL"     : xb_tokens(&HED) = "USING"
    xb_tokens(&HEE) = "BEEP"    : xb_tokens(&HEF) = "ERASE"   : xb_tokens(&HF0) = "AT"
    xb_tokens(&HF1) = "BASE"    : xb_tokens(&HF2) = "VAR"     : xb_tokens(&HF3) = "#"
    xb_tokens(&HF4) = "FIXED"   : xb_tokens(&HF5) = "PERMANENT": xb_tokens(&HF6) = "RELATIVE"
    xb_tokens(&HF7) = "SEQUENTIAL": xb_tokens(&HF8) = "INTERNAL": xb_tokens(&HF9) = "OUTPUT"
    xb_tokens(&HFA) = "UPDATE"  : xb_tokens(&HFB) = "APPEND"  : xb_tokens(&HFC) = "EOF"
    xb_tokens(&HFD) = "#"

    ' Two-Byte Escape Tokens (&HFD / &HFE + opcode) for TI XB & Geneve ABASIC
    abasic_tokens(&HB5) = "SIZE ("
    abasic_tokens(&HB6) = "ALL"
    abasic_tokens(&HB7) = "VALIDATE ("
    abasic_tokens(&HB8) = "BEEP"
    abasic_tokens(&HB9) = "ERASE"
    abasic_tokens(&HBA) = "USING"
    abasic_tokens(&HBB) = "AT ("
    abasic_tokens(&HC8) = "#"
End Sub

Function DetokenizeLine(raw() As UByte, ByVal start_pos As Long, ByVal end_pos As Long) As String
    Dim res As String = ""
    Dim p As Long = start_pos
    Dim in_rem As Boolean = False

    While p < end_pos
        Dim b As UByte = raw(p)
        If b = 0 Then Exit While

        If in_rem Then
            res &= Chr(b)
            p += 1
            Continue While
        End If

        ' Quoted string literal: &HC7 <len> <chars...>
        If b = &HC7 Then
            p += 1
            If p >= end_pos Then Exit While
            Dim slen As UByte = raw(p)
            p += 1
            res &= """"
            For k As Long = 0 To slen - 1
                If p + k < end_pos Then
                    Dim ch As UByte = raw(p + k)
                    res &= Chr(ch)
                    If ch = 34 Then res &= """"
                End If
            Next
            res &= """"
            p += slen
            Continue While
        End If

        ' Unquoted string / number literal: &HC8 <len> <chars...>
        If b = &HC8 Then
            p += 1
            If p >= end_pos Then Exit While
            Dim nlen As UByte = raw(p)
            p += 1
            For k As Long = 0 To nlen - 1
                If p + k < end_pos Then res &= Chr(raw(p + k))
            Next
            p += nlen
            Continue While
        End If

        ' 16-bit binary line number literal: &HC9 <hi_byte> <lo_byte>
        If b = &HC9 Then
            p += 1
            If p + 1 >= end_pos Then Exit While
            Dim target_line As UShort = (CUShort(raw(p)) Shl 8) Or raw(p + 1)
            If Len(res) > 0 And Right(res, 1) <> " " And Right(res, 1) <> ":" Then res &= " "
            res &= Str(target_line) & " "
            p += 2
            Continue While
        End If

        ' Two-byte escape prefix (&HFE) used by Myarc XBII & Geneve ABASIC
        If b = &HFE Then
            p += 1
            If p >= end_pos Then Exit While
            Dim ext_op As UByte = raw(p)
            p += 1
            If ext_op < &H80 Then
                res &= Chr(ext_op)
            ElseIf Len(abasic_tokens(ext_op)) > 0 Then
                res &= " " & abasic_tokens(ext_op)
            ElseIf Len(xb_tokens(ext_op)) > 0 Then
                res &= " " & xb_tokens(ext_op) & " "
            Else
                res &= " [ABASIC_" & Hex(ext_op, 2) & "] "
            End If
            Continue While
        End If

        ' Standard single-byte keyword/operator token (&H81..&HFC)
        If b >= &H81 Then
            Dim tok_str As String = xb_tokens(b)
            If Len(tok_str) > 0 Then
                Dim next_b As UByte = IIf(p + 1 < end_pos, raw(p + 1), 0)
                Select Case tok_str
                    Case "::", ",", ";", ":", ")", "(", "&", "#", "=", "<", ">", "+", "-", "*", "/", "^", "!"
                        res &= tok_str
                    Case "ABS", "ATN", "COS", "EXP", "INT", "LOG", "SGN", "SIN", "SQR", "TAN", _
                         "LEN", "CHR$", "RND", "SEG$", "POS", "VAL", "STR$", "ASC", "REC", _
                         "MAX", "MIN", "RPT$", "EOF", "AT", "SIZE", "VALIDATE"
                        If Len(res) > 0 And Right(res, 1) <> " " And Right(res, 1) <> ":" And Right(res, 1) <> "(" Then
                            res &= " "
                        End If
                        res &= tok_str
                        If next_b <> &HB7 Then res &= " "
                    Case Else
                        If Len(res) > 0 And Right(res, 1) <> " " And Right(res, 1) <> ":" And Right(res, 1) <> "(" Then
                            res &= " "
                        End If
                        res &= tok_str
                        If next_b <> &HB7 And next_b <> 0 Then res &= " "
                End Select
                If b = &H9A Or b = &H83 Then in_rem = True
            Else
                res &= " [TOK_" & Hex(b, 2) & "] "
            End If
            p += 1
            Continue While
        End If

        ' Standard ASCII identifier or character
        res &= Chr(b)
        p += 1
    Wend

    Return RTrim(res)
End Function

Function GetPhysicalSector(ByVal idx As Long, ByVal logical_sec As ULong) As Long
    If is_hard_disk Then
        ' Hard Drive FDR: data chains start at &H28, 4 bytes per cluster (start_au, end_au)
        Dim cur_sec_base As ULong = 0
        For c As Long = 0 To 53
            Dim off As Long = &H28 + (c * 4)
            Dim start_au As UShort = (CUShort(ti_files(idx).fdr_raw(off)) Shl 8) Or ti_files(idx).fdr_raw(off + 1)
            Dim end_au As UShort = (CUShort(ti_files(idx).fdr_raw(off + 2)) Shl 8) Or ti_files(idx).fdr_raw(off + 3)
            If start_au = 0 And end_au = 0 Then Exit For
            If end_au < start_au Then Exit For

            Dim num_aus As ULong = CULng(end_au - start_au) + 1
            Dim num_secs As ULong = num_aus * sectors_per_au
            If logical_sec < cur_sec_base + num_secs Then
                Return (CULng(start_au) * sectors_per_au) + (logical_sec - cur_sec_base)
            End If
            cur_sec_base += num_secs
        Next
        Return -1
    Else
        ' Floppy FDR: data chains start at &H1C, 3 bytes per cluster
        Dim prev_end As UShort = 0
        For c As Long = 0 To 75
            Dim off As Long = &H1C + (c * 3)
            Dim b0 As UByte = ti_files(idx).fdr_raw(off)
            Dim b1 As UByte = ti_files(idx).fdr_raw(off + 1)
            Dim b2 As UByte = ti_files(idx).fdr_raw(off + 2)
            If b0 = 0 And b1 = 0 And b2 = 0 Then Exit For

            Dim start_val As ULong = CULng(b0) Or (CULng(b1 And &H0F) Shl 8)
            Dim end_off As UShort = (CUShort(b1) Shr 4) Or (CUShort(b2) Shl 4)

            If logical_sec <= end_off Then
                ' On >720KB floppies, start_val is an AU number; end_off is always a sector offset
                Dim start_sec As ULong = start_val * floppy_au_sectors
                Return start_sec + (logical_sec - prev_end)
            End If
            prev_end = end_off + 1
        Next
        Return -1
    End If
End Function

Function TryDecodeXBProgram(ByVal idx As Long, ByVal is_iv254 As Boolean) As Boolean
    Dim raw() As UByte
    Dim raw_len As Long = 0
    Dim sec_data(0 To 255) As UByte
    Dim start_lnt As UShort = 0
    Dim end_lnt As UShort = 0
    Dim tok_base As Long = 0

    With ti_files(idx)
        If .total_sectors = 0 Or .total_sectors > 256 Then Return False
        ReDim raw(0 To (CLng(.total_sectors) * 256) - 1)

        If is_iv254 Then
            Dim rec_idx As Long = 0
            Dim has_abcd As Boolean = False
            Dim max_rlen As Long = IIf(.record_len > 0, .record_len, 254)

            For log_sec As ULong = 0 To .total_sectors - 1
                Dim phys_sec As Long = GetPhysicalSector(idx, log_sec)
                If phys_sec < 0 Then Exit For
                ReadSector(phys_sec, @sec_data(0))

                If (sec_data(0) = &HFF) Or (sec_data(0) > max_rlen) Then Exit For

                Dim pos_in_sec As Long = 0
                While pos_in_sec < 256
                    Dim rlen As UByte = sec_data(pos_in_sec)
                    If rlen = &HFF Then Exit While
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
            For log_sec As ULong = 0 To .total_sectors - 1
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
            Dim hdr_chk As UShort = (CUShort(raw(0)) Shl 8) Or raw(1)
            end_lnt = (CUShort(raw(2)) Shl 8) Or raw(3)
            start_lnt = (CUShort(raw(4)) Shl 8) Or raw(5)
            Dim calc_chk As UShort = end_lnt Xor start_lnt
            Dim prot_chk As UShort = CUShort((Not CULng(calc_chk)) + 1) And &HFFFF
            If hdr_chk <> calc_chk And hdr_chk <> prot_chk Then Return False
            If end_lnt < start_lnt Then Swap start_lnt, end_lnt
            Dim lnt_bytes As Long = CLng(end_lnt - start_lnt) + 1
            If lnt_bytes < 4 Or (lnt_bytes Mod 4) <> 0 Or (8 + lnt_bytes) >= raw_len Then Return False
            tok_base = 8 + lnt_bytes
        End If

        Dim lnt_offset As Long = IIf(is_iv254, 0, 8)
        Dim num_lines As Long = (CLng(end_lnt - start_lnt) + 1) \ 4
        Dim out_txt As String = ""

        ' Find lowest token start address (line_ptr - 1 for length byte) in the LNT.
        ' For INT/VAR 254 programs saved from 32K RAM, the LNT is in CPU RAM (>FFE7)
        ' while token lines are in VDP RAM (>37D7), so end_lnt+1 cannot be used as base.
        Dim min_tok_addr As Long = &H10000
        For i As Long = 0 To num_lines - 1
            Dim entry_off As Long = lnt_offset + (i * 4)
            Dim line_num As UShort = (CUShort(raw(entry_off)) Shl 8) Or raw(entry_off + 1)
            Dim line_ptr As UShort = (CUShort(raw(entry_off + 2)) Shl 8) Or raw(entry_off + 3)
            If line_num = 0 Or line_ptr = 0 Then Return False
            If CLng(line_ptr) - 1 < min_tok_addr Then min_tok_addr = CLng(line_ptr) - 1
        Next

        For i As Long = num_lines - 1 To 0 Step -1
            Dim entry_off As Long = lnt_offset + (i * 4)
            Dim line_num As UShort = (CUShort(raw(entry_off)) Shl 8) Or raw(entry_off + 1)
            Dim line_ptr As UShort = (CUShort(raw(entry_off + 2)) Shl 8) Or raw(entry_off + 3)

            Dim base_addr As Long = IIf(is_iv254, min_tok_addr, CLng(end_lnt) + 1)
            Dim rel_off As Long = CLng(line_ptr) - base_addr
            Dim tok_pos As Long = tok_base + rel_off
            If tok_pos <= tok_base Or tok_pos >= raw_len Then Return False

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

        For log_sec As ULong = 0 To .total_sectors - 1
            Dim phys_sec As Long = GetPhysicalSector(idx, log_sec)
            If phys_sec < 0 Then Exit For
            ReadSector(phys_sec, @sec_data(0))

            If (sec_data(0) = &HFF) Or (sec_data(0) > max_rlen) Then Exit For

            Dim pos_in_sec As Long = 0
            While pos_in_sec < 256
                Dim rec_len As UByte = sec_data(pos_in_sec)
                If rec_len = &HFF Then Exit While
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
    Dim rec_count As ULong = 0

    With ti_files(idx)
        Dim rlen As Long = .record_len
        If rlen = 0 Then rlen = 80
        Dim rps As Long = .records_per_sector
        If rps = 0 Then rps = 256 \ rlen

        For log_sec As ULong = 0 To .total_sectors - 1
            Dim phys_sec As Long = GetPhysicalSector(idx, log_sec)
            If phys_sec < 0 Then Exit For
            ReadSector(phys_sec, @sec_data(0))

            For r As Long = 0 To rps - 1
                If (.num_records > 0) And (rec_count >= .num_records) Then Exit For
                Dim pos_in_sec As Long = r * rlen
                If pos_in_sec + rlen > 256 Then Exit For

                If rlen = 128 Then
                    ' DIS/FIX 128 stores raw byte-stream files (e.g. PC/BBS ANSI with embedded CRLF & Ctrl+Z EOF)
                    Dim chunk As String = ""
                    For c As Long = 0 To 127
                        Dim b As UByte = sec_data(pos_in_sec + c)
                        If b = 26 OrElse b = 0 Then
                            out_txt &= chunk
                            .decoded_text = out_txt
                            Exit Sub
                        End If
                        chunk &= Chr(b)
                    Next
                    out_txt &= chunk
                Else
                    Dim line_str As String = Space(rlen)
                    For c As Long = 0 To rlen - 1
                        line_str[c] = sec_data(pos_in_sec + c)
                    Next
                    out_txt &= RTrim(line_str) & Chr(10)
                End If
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

Function AddTIDir(ByVal dname As String, ByVal parent As Long, ByVal ddr_au As UShort, ByVal fdir_sec As ULong) As Long
    If ti_dir_count > UBound(ti_dirs) Then
        ReDim Preserve ti_dirs(0 To ti_dir_count + 64)
    End If
    Dim idx As Long = ti_dir_count
    ti_dirs(idx).dirname = dname
    ti_dirs(idx).parent_dir = parent
    ti_dirs(idx).ddr_au = ddr_au
    ti_dirs(idx).fdir_sector = fdir_sec
    ti_dir_count += 1
    Return idx
End Function

Sub LoadFilesFromFDIR(ByVal dir_idx As Long, ByVal fdir_sec As ULong)
    If fdir_sec = 0 Or fdir_sec >= total_disk_sectors Then Exit Sub
    Dim fdir(0 To 255) As UByte
    ReadSector(fdir_sec, @fdir(0))

    ' Floppy FDIR uses all 128 slots; Hard Disk FDIR reserves slot 127 (&HFE) for parent DDR AU
    Dim max_entries As Long = IIf(is_hard_disk, 126, 127)

    For i As Long = 0 To max_entries
        Dim ptr_val As UShort = (CUShort(fdir(i * 2)) Shl 8) Or fdir(i * 2 + 1)
        If ptr_val = 0 Then Exit For

        Dim fdr_sec As ULong = IIf(is_hard_disk, CULng(ptr_val) * sectors_per_au, CULng(ptr_val))
        If fdr_sec = 0 Or fdr_sec >= total_disk_sectors Then Continue For

        If ti_file_count > UBound(ti_files) Then
            ReDim Preserve ti_files(0 To ti_file_count + 128)
        End If

        With ti_files(ti_file_count)
            .parent_dir = dir_idx
            .fdr_sector = fdr_sec
            ReadSector(fdr_sec, @.fdr_raw(0))

            Dim raw_name As String = Space(10)
            For c As Long = 0 To 9
                raw_name[c] = .fdr_raw(c)
            Next
            .filename = RTrim(raw_name)
            If .filename = "" Then Continue For

            .status_flags = .fdr_raw(&H0C)
            .records_per_sector = .fdr_raw(&H0D)
            .total_sectors = (CULng(.fdr_raw(&H0E)) Shl 8) Or .fdr_raw(&H0F)
            .eof_offset = .fdr_raw(&H10)
            .record_len = .fdr_raw(&H11)
            .num_records = (CULng(.fdr_raw(&H13)) Shl 8) Or .fdr_raw(&H12)

            ' Hard disk extended sector count (>65535 sectors) at &H26
            If is_hard_disk Then
                Dim ext_sec_hi As ULong = .fdr_raw(&H26)
                .total_sectors = .total_sectors Or (ext_sec_hi Shl 16)
            End If

            .file_gid = GetTIFileGID(.status_flags, .record_len)

            If .total_sectors = 0 Then
                .byte_size = 0
            ElseIf .eof_offset = 0 Then
                .byte_size = CLngInt(.total_sectors) * 256
            Else
                .byte_size = (CLngInt(.total_sectors - 1) * 256) + .eof_offset
            End If

            .is_decoded = False
            ' Only auto-decode reasonably sized files (< 64KB) so large HD binaries stay fast
            If .total_sectors <= 256 Then
                If (.status_flags And &H01) = &H01 Then
                    .is_decoded = TryDecodeXBProgram(ti_file_count, False)
                ElseIf ((.status_flags And &H82) = &H82) And (.record_len = 254) Then
                    .is_decoded = TryDecodeXBProgram(ti_file_count, True)
                ElseIf (.status_flags And &H02) = 0 Then
                    .is_decoded = True
                    If (.status_flags And &H80) = &H80 Then
                        DecodeDisVarFile(ti_file_count)
                    Else
                        DecodeDisFixFile(ti_file_count)
                    End If
                End If
            End If

            Print Using "[Dir #] \          \  &   \               \  Sec: #####  GID: #####  Decoded: &"; _
                dir_idx; .filename; Hex(.status_flags, 2); GetTIFileType(ti_file_count); _
                .total_sectors; .file_gid; IIf(.is_decoded, "YES (Text/BAS)", "NO  (TIFILES)")
        End With
        ti_file_count += 1
    Next
End Sub

Sub ParseHDDirectoryTree(ByVal dir_idx As Long, ByVal ddr_sec As ULong, ByVal depth As Long)
    If depth > 16 Or ddr_sec >= total_disk_sectors Then Exit Sub

    Dim ddr(0 To 255) As UByte
    ReadSector(ddr_sec, @ddr(0))

    ' FDIR AU pointer is at &H18..&H19 in both VIB (sector 0) and DDRs
    Dim fdir_au As UShort = (CUShort(ddr(&H18)) Shl 8) Or ddr(&H19)
    If fdir_au > 0 Then
        Dim fdir_sec As ULong = CULng(fdir_au) * sectors_per_au
        ti_dirs(dir_idx).fdir_sector = fdir_sec
        LoadFilesFromFDIR(dir_idx, fdir_sec)
    End If

    ' Subdirectory DDR AU pointers occupy slots &H1C..&HFE (up to 114 subdirectories)
    For s As Long = 0 To 113
        Dim off As Long = &H1C + (s * 2)
        Dim sub_au As UShort = (CUShort(ddr(off)) Shl 8) Or ddr(off + 1)
        If sub_au = 0 Then Continue For

        Dim sub_sec As ULong = CULng(sub_au) * sectors_per_au
        If sub_sec = 0 Or sub_sec >= total_disk_sectors Then Continue For

        Dim sub_ddr(0 To 255) As UByte
        ReadSector(sub_sec, @sub_ddr(0))

        ' Verify "DIR" signature at &H0D..&H0F
        If sub_ddr(&H0D) = Asc("D") And sub_ddr(&H0E) = Asc("I") And sub_ddr(&H0F) = Asc("R") Then
            Dim raw_dname As String = Space(10)
            For c As Long = 0 To 9
                raw_dname[c] = sub_ddr(c)
            Next
            Dim dname As String = RTrim(raw_dname)
            If Len(dname) > 0 Then
                Dim sub_idx As Long = AddTIDir(dname, dir_idx, sub_au, 0)
                Print "  Subdir [#" & sub_idx & "]: " & dname & " (AU " & sub_au & ", parent #" & dir_idx & ")"
                ParseHDDirectoryTree(sub_idx, sub_sec, depth + 1)
            End If
        End If
    Next
End Sub

Sub LoadTIDirectory()
    ReDim ti_dirs(0 To 63)
    ReDim ti_files(0 To 255)
    ti_dir_count = 0
    ti_file_count = 0

    Dim sec0(0 To 255) As UByte
    ReadSector(0, @sec0(0))

    Dim vol_raw As String = Space(10)
    For c As Long = 0 To 9
        vol_raw[c] = sec0(c)
    Next
    Dim vol_name As String = RTrim(vol_raw)

    ' Detect Floppy ("DSK" at &H0D..&H0F) vs Hard Disk (SCSI/HFDC/IDE)
    If sec0(&H0D) = Asc("D") And sec0(&H0E) = Asc("S") And sec0(&H0F) = Asc("K") Then
        is_hard_disk = False
        sectors_per_au = 1

        Dim vib_secs As UShort = (CUShort(sec0(&H0A)) Shl 8) Or sec0(&H0B)
        If vib_secs > 2880 Then
            floppy_au_sectors = 4
        ElseIf vib_secs > 1440 Then
            floppy_au_sectors = 2
        Else
            floppy_au_sectors = 1
        End If

        Print "Volume [" & vol_name & "] - TI Floppy (" & vib_secs & " sectors)"
        Dim root_idx As Long = AddTIDir("", -1, 0, 1)
        LoadFilesFromFDIR(root_idx, 1)

        ' Myarc FDC/HFDC Floppy Subdirectories (up to 3 slots at &H14, &H20, &H2C)
        For d As Long = 0 To 2
            Dim base_off As Long = &H14 + (d * 12)
            Dim sub_fdir As UShort = (CUShort(sec0(base_off + 10)) Shl 8) Or sec0(base_off + 11)
            If sub_fdir > 0 And sub_fdir < total_disk_sectors Then
                Dim sub_raw As String = Space(10)
                For c As Long = 0 To 9
                    sub_raw[c] = sec0(base_off + c)
                Next
                Dim sub_name As String = RTrim(sub_raw)
                If Len(sub_name) > 0 Then
                    Dim sub_idx As Long = AddTIDir(sub_name, root_idx, 0, sub_fdir)
                    Print "  Floppy Subdir: " & sub_name & " (FDIR sector " & sub_fdir & ")"
                    LoadFilesFromFDIR(sub_idx, sub_fdir)
                End If
            End If
        Next
    Else
        is_hard_disk = True
        sectors_per_au = ((sec0(&H10) Shr 4) And &H0F) + 1
        Dim total_aus As UShort = (CUShort(sec0(&H0A)) Shl 8) Or sec0(&H0B)
        Print "Volume [" & vol_name & "] - Geneve/TI Hard Drive (SCSI/HFDC: " & total_aus & " AUs, " & sectors_per_au & " sec/AU)"

        Dim root_idx As Long = AddTIDir("", -1, 0, 0)
        ParseHDDirectoryTree(root_idx, 0, 0)
    End If

    Print "Loaded " & ti_file_count & " files across " & ti_dir_count & " directories from " & dsk_filename
End Sub

Function FindTIDir(ByVal path As String) As Long
    path = UCase(path)
    If path = "/" Or path = "" Then Return 0
    If Left(path, 1) = "/" Then path = Mid(path, 2)
    If Right(path, 1) = "/" Then path = Left(path, Len(path) - 1)

    Dim cur_dir As Long = 0
    Dim pos_start As Long = 1

    While pos_start <= Len(path)
        Dim slash_pos As Long = InStr(pos_start, path, "/")
        Dim part As String
        If slash_pos = 0 Then
            part = Mid(path, pos_start)
            pos_start = Len(path) + 1
        Else
            part = Mid(path, pos_start, slash_pos - pos_start)
            pos_start = slash_pos + 1
        End If

        Dim found As Long = -1
        For d As Long = 1 To ti_dir_count - 1
            If ti_dirs(d).parent_dir = cur_dir And UCase(ti_dirs(d).dirname) = part Then
                found = d
                Exit For
            End If
        Next
        If found < 0 Then Return -1
        cur_dir = found
    Wend

    Return cur_dir
End Function

Function FindTIFile(ByVal path As String) As Long
    path = UCase(path)
    If Left(path, 1) = "/" Then path = Mid(path, 2)
    If path = "" Then Return -1

    Dim parent_idx As Long = 0
    Dim fname As String = path

    ' Find last slash to separate parent directory path from filename
    Dim last_slash As Long = 0
    For p As Long = Len(path) To 1 Step -1
        If Mid(path, p, 1) = "/" Then
            last_slash = p
            Exit For
        End If
    Next

    If last_slash > 0 Then
        Dim dir_part As String = Left(path, last_slash - 1)
        fname = Mid(path, last_slash + 1)
        parent_idx = FindTIDir(dir_part)
        If parent_idx < 0 Then Return -1
    End If

    For i As Long = 0 To ti_file_count - 1
        If ti_files(i).parent_dir = parent_idx And UCase(ti_files(i).filename) = fname Then
            Return i
        End If
    Next
    Return -1
End Function

Function ti_getattr CDecl (ByVal path As ZString Ptr, ByVal stbuf As stat_t Ptr) As Long
    Dim p As UByte Ptr = Cast(UByte Ptr, stbuf)
    For i As Long = 0 To SizeOf(stat_t) - 1
        p[i] = 0
    Next

    Dim sPath As String = *path
    Dim dir_idx As Long = FindTIDir(sPath)
    If dir_idx >= 0 Then
        stbuf->st_mode = &o040755
        stbuf->st_nlink = 2
        stbuf->st_uid = mount_uid
        stbuf->st_gid = gid_994dir
        Return 0
    End If

    Dim file_idx As Long = FindTIFile(sPath)
    If file_idx >= 0 Then
        stbuf->st_mode = &o100444
        stbuf->st_nlink = 1
        stbuf->st_uid = mount_uid
        stbuf->st_gid = ti_files(file_idx).file_gid
        If ti_files(file_idx).is_decoded Then
            stbuf->st_size = Len(ti_files(file_idx).decoded_text)
        Else
            stbuf->st_size = 128 + (CLngInt(ti_files(file_idx).total_sectors) * 256)
        End If
        Return 0
    End If

    Return -2
End Function

Function ti_readdir CDecl (ByVal path As ZString Ptr, ByVal buf As Any Ptr, ByVal filler As fuse_fill_dir_t, ByVal offset As LongInt, ByVal fi As Any Ptr) As Long
    Dim dir_idx As Long = FindTIDir(*path)
    If dir_idx < 0 Then Return -2

    filler(buf, @".", 0, 0)
    filler(buf, @"..", 0, 0)

    For d As Long = 1 To ti_dir_count - 1
        If ti_dirs(d).parent_dir = dir_idx Then
            filler(buf, StrPtr(ti_dirs(d).dirname), 0, 0)
        End If
    Next

    For i As Long = 0 To ti_file_count - 1
        If ti_files(i).parent_dir = dir_idx And Len(ti_files(i).filename) > 0 Then
            filler(buf, StrPtr(ti_files(i).filename), 0, 0)
        End If
    Next

    Return 0
End Function

Function ti_open CDecl (ByVal path As ZString Ptr, ByVal fi As Any Ptr) As Long
    If FindTIFile(*path) < 0 Then Return -2
    Return 0
End Function

Function ti_read CDecl (ByVal path As ZString Ptr, ByVal buf As ZString Ptr, ByVal size As ULongInt, ByVal offset As LongInt, ByVal fi As Any Ptr) As Long
    Dim idx As Long = FindTIFile(*path)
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
        Dim log_sec As ULong = data_pos \ 256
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
    Print "Usage: ti99fuse <image.dsk|image.hd> <mount_point>"
    End 1
End If

mount_uid = getuid()
default_gid = getgid()
gid_994dir = Resolve994Group("994dir", GID_994_DIR)

InitXBTokens()
If Not BuildDiskSectorMap() Then
    Print "Error: Unrecognized or empty disk image " & dsk_filename
    End 1
End If
LoadTIDirectory()

Dim ops As fuse_operations
ops.getattr = @ti_getattr
ops.readdir = @ti_readdir
ops.open = @ti_open
ops.read = @ti_read

Dim args(0 To 5) As ZString Ptr
Dim argc As Long = 4
args(0) = @"ti99fuse"
args(1) = @"-f"
args(2) = @"-s"
If CanUseAllowOther() Then
    args(3) = @"-o"
    args(4) = @"allow_other,default_permissions"
    args(5) = StrPtr(mount_point)
    argc = 6
Else
    Print "Note: 'user_allow_other' not enabled in /etc/fuse.conf; mounting private to current user."
    args(3) = StrPtr(mount_point)
    argc = 4
End If

Print "Mounting " & dsk_filename & " at " & mount_point & "..."
fuse_main_real(argc, @args(0), @ops, SizeOf(fuse_operations), 0)
