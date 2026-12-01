<?xml version="1.0" encoding="UTF-8"?>
<!--
  Context-free rules for the messages a platform sends (FTI beta v1.0: FTI004, FTI010, FTI030).
  Each assertion carries the ID of the test case it belongs to in @role, so that a failed assertion maps to a
  finding of that test case. Rules that need other messages or the test context are implemented in code.
  The rules are those of formats/ri-v0.5/schematron/messages.sch, rewritten for this format; the rules the
  schemas of this format enforce themselves (UUID scheme of the IDs, document type code) are left out.
-->
<sch:schema xmlns:sch="http://purl.oclc.org/dsdl/schematron" queryBinding="xslt3">
  <sch:title>eFTI platform messages (fti-beta-v1.0)</sch:title>

  <sch:ns prefix="r004" uri="urn:eu:move:eFTI:data:standard:FTI004UploadIdentifierRequest:1"/>
  <sch:ns prefix="r010" uri="urn:eu:move:eFTI:data:standard:FTI010GetCmdsResponse:1"/>
  <sch:ns prefix="r030" uri="urn:eu:move:eFTI:data:standard:FTI030LodgeFollowUpCommResponse:1"/>
  <sch:ns prefix="ram" uri="urn:eu:move:eFTI:data:standard:ReusableAggregateBusinessInformationEntity:34"/>
  <sch:ns prefix="udt" uri="urn:eu:move:eFTI:data:standard:UnqualifiedDataType:34"/>
  <sch:ns prefix="xs" uri="http://www.w3.org/2001/XMLSchema"/>

  <!-- Status codes meaning success; the validator passes status.success of format.properties -->
  <sch:let name="successStatus" value="('C')"/>
  <!-- RFC 9562 UUID version 4 (version nibble 4, variant 10xx); hex digits are case-insensitive on input -->
  <sch:let name="uuidV4" value="'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-4[0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$'"/>

  <!-- The schema fixes the scheme (RFC 9562-4) but only limits the length of the value -->
  <sch:pattern id="uuids">
    <sch:rule context="ram:UniqueIDSetUniqueIDSet/ram:DatasetID">
      <sch:assert role="T-DAT-01" test="matches(., $uuidV4)">
        The data set ID '<sch:value-of select="."/>' is not a UUID version 4 (RFC 9562).
      </sch:assert>
    </sch:rule>
    <sch:rule context="/*/*:ExchangedDocument/ram:ID">
      <sch:assert role="T-DAT-01" test="matches(., $uuidV4)">
        The message instance ID '<sch:value-of select="."/>' (eFTI1) is not a UUID version 4 (RFC 9562).
      </sch:assert>
    </sch:rule>
  </sch:pattern>

  <!-- The XSD only limits the characters and length of a date. A value not matching its format code stays unchanged
       by replace() and therefore cannot be cast either. -->
  <sch:pattern id="date-values">
    <sch:rule context="udt:DateTimeString">
      <sch:let name="value" value="normalize-space(.)"/>
      <sch:let name="isoDateTime" value="
        if (@format = '102') then replace($value, '^(\d{4})(\d{2})(\d{2})$', '$1-$2-$3T00:00:00')
        else if (@format = '203') then replace($value, '^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})$', '$1-$2-$3T$4:$5:00')
        else if (@format = '204') then replace($value, '^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})$', '$1-$2-$3T$4:$5:$6')
        else if (@format = '207') then replace($value, '^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})([+\-]\d{2})(\d{2})$', '$1-$2-$3T$4:$5:$6$7:$8')
        else replace($value, '^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})([+\-]\d{2})(\d{2})$', '$1-$2-$3T$4:$5:00$6:$7')"/>
      <sch:assert role="T-DAT-01" test="$isoDateTime castable as xs:dateTime">
        The value '<sch:value-of select="."/>' of <sch:value-of select="local-name(..)"/> is not a real date and time in
        format code <sch:value-of select="@format"/> (102 = CCYYMMDD, 203 = CCYYMMDDHHMM, 204 = CCYYMMDDHHMMSS,
        205 = CCYYMMDDHHMMZHHMM, 207 = CCYYMMDDHHMMSSZHHMM).
      </sch:assert>
    </sch:rule>
  </sch:pattern>

  <!-- Del. Reg. (EU) 2024/2024 allows no format 203 on these identifiers -->
  <sch:pattern id="identifier-date-formats">
    <sch:rule context="ram:CarrierAcceptanceDateTime/udt:DateTimeString
                       | ram:DeliveryTransportEvent/ram:ActualOccurrenceDateTime/udt:DateTimeString
                       | ram:CarrierAcceptanceDateParameterScope/ram:SpecifiedDateTime/udt:DateTimeString
                       | ram:DeliveryDateParameterScope/ram:SpecifiedDateTime/udt:DateTimeString">
      <sch:assert role="T-DAT-01" test="not(@format = '203')">
        Format code 203 is not allowed on <sch:value-of select="local-name(../..)"/>.
      </sch:assert>
    </sch:rule>
  </sch:pattern>

  <sch:pattern id="status-logic">
    <sch:rule context="/r010:FTI010GetCmdsResponse[r010:ExchangedDocument/ram:StatusCode = $successStatus]">
      <sch:assert role="T-DAT-02" test="exists(r010:SpecifiedSupplyChainConsignment)">
        A data response with success status '<sch:value-of select="r010:ExchangedDocument/ram:StatusCode"/>' does not carry the data set.
      </sch:assert>
      <sch:assert role="T-DAT-02" test="empty(r010:ExchangedDocument/ram:IncludedNote)">
        A data response with success status '<sch:value-of select="r010:ExchangedDocument/ram:StatusCode"/>' carries an error note.
      </sch:assert>
    </sch:rule>
    <sch:rule context="/r010:FTI010GetCmdsResponse">
      <sch:assert role="T-DAT-02" test="normalize-space(string-join(r010:ExchangedDocument/ram:IncludedNote/ram:Content)) != ''">
        A data response with status '<sch:value-of select="r010:ExchangedDocument/ram:StatusCode"/>' does not carry an error text (eFTI8).
      </sch:assert>
      <sch:assert role="T-DAT-02" test="empty(r010:SpecifiedSupplyChainConsignment)">
        A data response with status '<sch:value-of select="r010:ExchangedDocument/ram:StatusCode"/>' carries a data set.
      </sch:assert>
    </sch:rule>
    <sch:rule context="/r030:FTI030LodgeFollowUpCommResponse[not(r030:ExchangedDocument/ram:StatusCode = $successStatus)]">
      <sch:assert role="T-DAT-02" test="normalize-space(string-join(r030:ExchangedDocument/ram:IncludedNote/ram:Content)) != ''">
        A follow-up acknowledgement with status '<sch:value-of select="r030:ExchangedDocument/ram:StatusCode"/>' does not carry an error text (eFTI8).
      </sch:assert>
    </sch:rule>
  </sch:pattern>

  <!-- The message type code is not restricted per message by the schema -->
  <sch:pattern id="type-code">
    <sch:rule context="/*/*:ExchangedDocument/ram:TypeCode">
      <sch:assert role="T-DAT-02" test="concat('FTI', .) = substring(local-name(/*), 1, 6)">
        The payload type code '<sch:value-of select="."/>' (eFTI2) does not match the message <sch:value-of select="local-name(/*)"/>.
      </sch:assert>
    </sch:rule>
  </sch:pattern>

  <sch:pattern id="identifier-set">
    <sch:rule context="/r004:FTI004UploadIdentifierRequest/r004:EFTIIDInformation/ram:UniqueIDSetUniqueIDSet/ram:ParameterIDSetCriteria">
      <sch:assert role="T-DAT-03" test="exists(ram:MainCarriageModeCodeParameterScope/ram:TransportModeParameterCode)">
        The identifier upload does not contain the mode of transport.
      </sch:assert>
      <!-- One list per field: the lists of the equipment that are present must be equally long, otherwise their
           entries cannot be assigned to the equipment -->
      <sch:assert role="T-DAT-03" test="every $scope in (ram:UsedTransportEquipmentCategoryCodeParameterScope, ram:UsedTransportEquipmentRegistrationCountryParameterScope, ram:UsedTransportEquipmentSequenceNumberParameterScope)
                                        satisfies count($scope/*) = count(ram:UsedTransportEquipmentIDParameterScope/ram:ID)">
        The lists of the used transport equipment (IDs, category codes, registration countries, sequence numbers) do not have the same number of entries.
      </sch:assert>
      <sch:assert role="T-DAT-03" test="every $scope in (ram:CarriedTransportEquipmentCategoryCodeParameterScope, ram:CarriedTransportEquipmentSequenceNumberParameterScope)
                                        satisfies count($scope/*) = count(ram:CarriedTransportEquipmentIDParameterScope/ram:ID)">
        The lists of the carried transport equipment (IDs, category codes, sequence numbers) do not have the same number of entries.
      </sch:assert>
    </sch:rule>
  </sch:pattern>
</sch:schema>
