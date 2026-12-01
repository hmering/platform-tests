<?xml version="1.0" encoding="UTF-8"?>
<!--
  Derives the identifier set of an upload (FTI004, ParameterIDSetCriteria) from a data set of this format
  (FTI010, SpecifiedSupplyChainConsignment). Used by the pseudo-platform; a real platform builds the set itself.

  FTI beta v1.0 holds one list per field instead of one entry per transport equipment. The lists are written in
  document order of the equipment, with one entry per equipment in every list that has a value for any of them
  (an empty entry is not possible, so equipment without the value is skipped: see docs/fti-beta-v1.0.md,
  "Known gaps of the schema").

  XSLT 1.0 on purpose: it runs in any processor.
-->
<xsl:stylesheet version="1.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:rsm="urn:eu:move:eFTI:data:standard:FTI010GetCmdsResponse:1"
                xmlns:ram="urn:eu:move:eFTI:data:standard:ReusableAggregateBusinessInformationEntity:34"
                xmlns:udt="urn:eu:move:eFTI:data:standard:UnqualifiedDataType:34"
                xmlns="urn:eu:move:eFTI:data:standard:ReusableAggregateBusinessInformationEntity:34"
                exclude-result-prefixes="rsm ram">

  <!-- Dangerous goods indication code (CL-058) sent when the data set holds dangerous goods. The data set does not
       carry this code, so it cannot be derived; 2 fits the dangerous goods of the test data (UN 1263, PG II). -->
  <xsl:param name="dangerousGoodsCode" select="'2'"/>

  <xsl:output method="xml" indent="yes" encoding="UTF-8"/>

  <xsl:template match="/rsm:SpecifiedSupplyChainConsignment">
    <xsl:variable name="movement" select="ram:MainCarriageLogisticsTransportMovement[1]"/>
    <xsl:variable name="means" select="$movement/ram:UsedLogisticsTransportMeans"/>
    <xsl:variable name="used" select="ram:UtilizedLogisticsTransportEquipment"/>
    <xsl:variable name="carried" select="$used/ram:CarriedAssociatedTransportEquipment"/>
    <ParameterIDSetCriteria>
      <xsl:call-template name="date">
        <xsl:with-param name="name" select="'CarrierAcceptanceDateParameterScope'"/>
        <xsl:with-param name="value" select="ram:CarrierAcceptanceDateTime/udt:DateTimeString"/>
      </xsl:call-template>
      <xsl:call-template name="country">
        <xsl:with-param name="name" select="'CarrierAcceptanceCountryParameterScope'"/>
        <xsl:with-param name="value" select="ram:CarrierAcceptanceLogisticsLocation/ram:PostalTradeAddress/ram:CountryID"/>
      </xsl:call-template>
      <xsl:call-template name="date">
        <xsl:with-param name="name" select="'DeliveryDateParameterScope'"/>
        <xsl:with-param name="value" select="ram:DeliveryTransportEvent/ram:ActualOccurrenceDateTime/udt:DateTimeString"/>
      </xsl:call-template>
      <xsl:call-template name="country">
        <xsl:with-param name="name" select="'DeliveryCountryParameterScope'"/>
        <xsl:with-param name="value" select="ram:ConsigneeReceiptLogisticsLocation/ram:PostalTradeAddress/ram:CountryID"/>
      </xsl:call-template>
      <xsl:if test=".//ram:ApplicableTransportDangerousGoods">
        <DangerousGoodsIndicationCodeParameterScope>
          <DangerousGoodsIndicationParameterCode><xsl:value-of select="$dangerousGoodsCode"/></DangerousGoodsIndicationParameterCode>
        </DangerousGoodsIndicationCodeParameterScope>
      </xsl:if>
      <xsl:if test="$means/ram:ID">
        <MainCarriageTransportMeansIDParameterScope>
          <ID><xsl:value-of select="$means/ram:ID"/></ID>
        </MainCarriageTransportMeansIDParameterScope>
      </xsl:if>
      <xsl:if test="$movement/ram:ModeCode">
        <MainCarriageModeCodeParameterScope>
          <TransportModeParameterCode><xsl:value-of select="$movement/ram:ModeCode"/></TransportModeParameterCode>
        </MainCarriageModeCodeParameterScope>
      </xsl:if>
      <xsl:if test="$means/ram:TypeCode">
        <MainCarriageTransportMeansTypeCodeParameterScope>
          <TransportMeansParameterCode><xsl:value-of select="$means/ram:TypeCode"/></TransportMeansParameterCode>
        </MainCarriageTransportMeansTypeCodeParameterScope>
      </xsl:if>
      <xsl:call-template name="country">
        <xsl:with-param name="name" select="'TransportMeansRegistrationCountryParameterScope'"/>
        <xsl:with-param name="value" select="$means/ram:RegistrationTradeCountry/ram:ID"/>
      </xsl:call-template>
      <xsl:call-template name="list">
        <xsl:with-param name="name" select="'UsedTransportEquipmentIDParameterScope'"/>
        <xsl:with-param name="item" select="'ID'"/>
        <xsl:with-param name="values" select="$used/ram:ID"/>
      </xsl:call-template>
      <xsl:call-template name="list">
        <xsl:with-param name="name" select="'UsedTransportEquipmentCategoryCodeParameterScope'"/>
        <xsl:with-param name="item" select="'TransportEquipmentCategoryParameterCode'"/>
        <xsl:with-param name="values" select="$used/ram:CategoryCode"/>
      </xsl:call-template>
      <xsl:call-template name="list">
        <xsl:with-param name="name" select="'UsedTransportEquipmentRegistrationCountryParameterScope'"/>
        <xsl:with-param name="item" select="'CountryID'"/>
        <xsl:with-param name="values" select="$used/ram:RegistrationTradeCountry/ram:ID"/>
      </xsl:call-template>
      <xsl:call-template name="list">
        <xsl:with-param name="name" select="'UsedTransportEquipmentSequenceNumberParameterScope'"/>
        <xsl:with-param name="item" select="'SequenceNumeric'"/>
        <xsl:with-param name="values" select="$used/ram:SequenceNumeric"/>
      </xsl:call-template>
      <xsl:call-template name="list">
        <xsl:with-param name="name" select="'CarriedTransportEquipmentIDParameterScope'"/>
        <xsl:with-param name="item" select="'ID'"/>
        <xsl:with-param name="values" select="$carried/ram:ID"/>
      </xsl:call-template>
      <xsl:call-template name="list">
        <xsl:with-param name="name" select="'CarriedTransportEquipmentCategoryCodeParameterScope'"/>
        <xsl:with-param name="item" select="'TransportEquipmentCategoryParameterCode'"/>
        <xsl:with-param name="values" select="$carried/ram:CategoryCode"/>
      </xsl:call-template>
      <xsl:call-template name="list">
        <xsl:with-param name="name" select="'CarriedTransportEquipmentSequenceNumberParameterScope'"/>
        <xsl:with-param name="item" select="'SequenceNumeric'"/>
        <xsl:with-param name="values" select="$carried/ram:SequenceNumeric"/>
      </xsl:call-template>
    </ParameterIDSetCriteria>
  </xsl:template>

  <xsl:template name="date">
    <xsl:param name="name"/>
    <xsl:param name="value"/>
    <xsl:if test="$value">
      <xsl:element name="{$name}">
        <SpecifiedDateTime>
          <udt:DateTimeString format="{$value/@format}"><xsl:value-of select="$value"/></udt:DateTimeString>
        </SpecifiedDateTime>
      </xsl:element>
    </xsl:if>
  </xsl:template>

  <xsl:template name="country">
    <xsl:param name="name"/>
    <xsl:param name="value"/>
    <xsl:if test="$value">
      <xsl:element name="{$name}">
        <CountryID><xsl:value-of select="$value"/></CountryID>
      </xsl:element>
    </xsl:if>
  </xsl:template>

  <xsl:template name="list">
    <xsl:param name="name"/>
    <xsl:param name="item"/>
    <xsl:param name="values"/>
    <xsl:if test="$values">
      <xsl:element name="{$name}">
        <xsl:for-each select="$values">
          <xsl:element name="{$item}"><xsl:value-of select="."/></xsl:element>
        </xsl:for-each>
      </xsl:element>
    </xsl:if>
  </xsl:template>
</xsl:stylesheet>
